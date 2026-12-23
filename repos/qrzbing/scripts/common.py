from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
import tomllib
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
EVAL_NIX = REPO_ROOT / "scripts" / "eval-pkgs.nix"
NVFETCHER_TOML = REPO_ROOT / "nvfetcher.toml"
CACHIX_TOML = REPO_ROOT / "cachix.toml"
SOURCES_DIR = REPO_ROOT / "_sources"
FLAKE_LOCK = REPO_ROOT / "flake.lock"

_TOOL_CACHE: dict[tuple[str, str], str] = {}


@dataclass
class PackageInfo:
    name: str
    pname: str
    version: str
    channel: str  # "nvfetcher" | "nix-update" | "custom" | "skipped"
    main_program: str | None = None
    available: bool = True
    skip_update: bool = False
    nix_update_args: list[str] = field(default_factory=list)
    nvfetcher_sources: list[str] = field(default_factory=list)
    pos_file: str | None = None
    custom_script: Path | None = None


def ensure_tool(binary: str, attr: str | None = None) -> str:
    """Return path to `binary`, resolving from locked nixpkgs if not on PATH."""
    attr_name = attr or binary
    key = (binary, attr_name)
    if key in _TOOL_CACHE:
        return _TOOL_CACHE[key]

    found = shutil.which(binary)
    if found:
        _TOOL_CACHE[key] = found
        return found

    expr = (
        f"let lock = builtins.fromJSON (builtins.readFile {FLAKE_LOCK}); "
        f"pkgs = import (builtins.fetchTree lock.nodes.nixpkgs.locked) {{}}; "
        f"in pkgs.{attr_name}"
    )
    out = subprocess.run(
        ["nix-build", "--no-out-link", "--expr", expr],
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()
    tool_path = str(Path(out) / "bin" / binary)
    if not os.path.isfile(tool_path):
        raise RuntimeError(f"Expected binary {tool_path} from nixpkgs.{attr_name}")
    _TOOL_CACHE[key] = tool_path
    return tool_path


def make_nvfetcher_keyfile(tmpdir: Path) -> Path | None:
    """Create a temporary nvchecker keyfile if a GitHub token is in the environment."""
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if not token:
        return None
    keyfile = tmpdir / "keyfile.toml"
    escaped = token.replace("\\", "\\\\").replace('"', '\\"')
    keyfile.write_text(f'[keys]\ngithub = "{escaped}"\n', encoding="utf-8")
    os.chmod(keyfile, 0o600)
    return keyfile


def eval_packages_metadata() -> dict[str, dict[str, Any]]:
    """Evaluate all package derivations in default.nix via scripts/eval-pkgs.nix."""
    expr = f"""
let
  set = import {EVAL_NIX} {{}};
  isReserved = n: n == "lib" || n == "overlays" || n == "nixosModules";
  isDrv = v: builtins.isAttrs v && (v.type or null) == "derivation";
  shouldRecurse = v: builtins.isAttrs v && (v.recurseForDerivations or false);
  collect = prefix: attrs:
    builtins.concatLists (map (n:
      let
        v = attrs.${{n}};
        attrPath = if prefix == "" then n else "${{prefix}}.${{n}}";
      in
      if prefix == "" && isReserved n then [ ]
      else if isDrv v then
        let
          verPos = builtins.unsafeGetAttrPos "version" v;
          metaPos = v.meta.position or null;
          posFile =
            if verPos != null then verPos.file
            else if metaPos != null then builtins.head (builtins.split ":" metaPos)
            else null;
        in [
          {{
            name = attrPath;
            value = {{
              pname = v.pname or n;
              version = v.version or "";
              mainProgram = v.meta.mainProgram or null;
              available = v.meta.available or true;
              skipUpdate = v.passthru.skipUpdate or false;
              nixUpdateArgs = v.passthru.nixUpdateArgs or [];
              nvfetcherSources = v.passthru.nvfetcherSources or [];
              posFile = posFile;
            }};
          }}
        ]
      else if shouldRecurse v then
        collect attrPath v
      else
        [ ]
    ) (builtins.attrNames attrs));
in
builtins.listToAttrs (collect "" set)
"""
    res = subprocess.run(
        ["nix-instantiate", "--eval", "--strict", "--json", "--expr", expr],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
    )
    if res.returncode != 0:
        raise RuntimeError(f"Failed to evaluate packages:\n{res.stderr.strip()}")
    return json.loads(res.stdout)


def load_nvfetcher_names() -> set[str]:
    if not NVFETCHER_TOML.exists():
        return set()
    with NVFETCHER_TOML.open("rb") as f:
        data = tomllib.load(f)
    return {k for k, v in data.items() if isinstance(v, dict)}


def find_custom_script(pkg_name: str, pos_file: str | None = None) -> Path | None:
    candidate_dirs: list[Path] = []
    pkgs_root = (REPO_ROOT / "pkgs").resolve()
    if pos_file:
        pos_dir = Path(pos_file).resolve().parent
        try:
            pos_dir.relative_to(pkgs_root)
        except ValueError:
            pass
        else:
            candidate_dirs.append(pos_dir)

    leaf = pkg_name.rsplit(".", 1)[-1]
    candidate_dirs.append(REPO_ROOT / "pkgs" / leaf)
    if pkgs_root.is_dir():
        for category_dir in sorted(pkgs_root.iterdir()):
            if category_dir.is_dir():
                candidate_dirs.append(category_dir / leaf)

    seen: set[Path] = set()
    for pkg_dir in candidate_dirs:
        resolved = pkg_dir.resolve()
        if resolved in seen:
            continue
        seen.add(resolved)
        for filename in ("update.sh", "update.py"):
            candidate = pkg_dir / filename
            if candidate.is_file() and os.access(candidate, os.X_OK):
                return candidate
    return None


def discover_packages() -> dict[str, PackageInfo]:
    """Discover all NUR packages and assign each to a single update channel."""
    meta_map = eval_packages_metadata()
    nvfetcher_names = load_nvfetcher_names()

    packages: dict[str, PackageInfo] = {}
    conflicts: list[str] = []

    for name in sorted(meta_map.keys()):
        meta = meta_map[name]
        declared_nvfetcher = list(meta.get("nvfetcherSources") or [])
        if declared_nvfetcher:
            missing = [s for s in declared_nvfetcher if s not in nvfetcher_names]
            if missing:
                raise RuntimeError(
                    f"{name}: missing nvfetcher.toml section(s): {', '.join(missing)}"
                )
            pkg_nvfetcher = declared_nvfetcher
        elif name in nvfetcher_names:
            pkg_nvfetcher = [name]
        else:
            pkg_nvfetcher = []
        in_nvfetcher = bool(pkg_nvfetcher)
        custom_script = find_custom_script(name, meta.get("posFile"))
        skip = bool(meta.get("skipUpdate"))

        if skip:
            channel = "skipped"
        elif in_nvfetcher and custom_script is not None:
            conflicts.append(
                f"{name}: present in both nvfetcher.toml and {custom_script.relative_to(REPO_ROOT)}"
            )
            continue
        elif in_nvfetcher:
            channel = "nvfetcher"
        elif custom_script is not None:
            channel = "custom"
        else:
            channel = "nix-update"

        packages[name] = PackageInfo(
            name=name,
            pname=meta.get("pname") or name,
            version=meta.get("version") or "",
            channel=channel,
            main_program=meta.get("mainProgram"),
            available=bool(meta.get("available", True)),
            skip_update=skip,
            nix_update_args=list(meta.get("nixUpdateArgs") or []),
            nvfetcher_sources=pkg_nvfetcher,
            pos_file=meta.get("posFile"),
            custom_script=custom_script,
        )

    if conflicts:
        joined = "\n  - ".join(conflicts)
        raise RuntimeError(
            f"Single-owner update channel violation:\n  - {joined}\n"
            "Each package may belong to only one update channel."
        )

    return packages


def select_packages(
    all_pkgs: dict[str, PackageInfo], requested: list[str]
) -> list[PackageInfo]:
    if not requested:
        return list(all_pkgs.values())
    unknown = [name for name in requested if name not in all_pkgs]
    if unknown:
        raise RuntimeError(
            f"Unknown package(s): {', '.join(unknown)}. "
            f"Available: {', '.join(sorted(all_pkgs.keys()))}"
        )
    return [all_pkgs[name] for name in requested]


def build_tool_env(*tools: tuple[str, str | None]) -> dict[str, str]:
    """Return a copy of os.environ with resolved tool directories prepended to PATH."""
    env = os.environ.copy()
    extra_dirs: list[str] = []
    for binary, attr in tools:
        bin_dir = str(Path(ensure_tool(binary, attr)).parent)
        if bin_dir not in extra_dirs:
            extra_dirs.append(bin_dir)
    if extra_dirs:
        env["PATH"] = os.pathsep.join(extra_dirs + [env.get("PATH", "")])
    return env
