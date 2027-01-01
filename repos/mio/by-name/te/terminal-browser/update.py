#!/usr/bin/env python3
"""Update terminal-browser and the pins that must move with it.

terminal-browser pins agent-browser in scripts/agent-browser.sh, requires a
specific patched Electron version in pixel/packages/pixel/package.json, and
ships two independent Cargo crates (pixel/engine and native).  The
from-source package also locks the Electron/Chromium source tree in
electron-info.json, which must move with the Electron version.  Keep the main
source, pnpm dependencies, agent-browser, Electron source pins, and vendor
hashes in sync.
"""

import base64
import json
import os
import re
import subprocess
import sys
import tempfile
from datetime import UTC, datetime
from pathlib import Path

PKG_REL = Path("by-name/te/terminal-browser/package.nix")
ELECTRON_INFO_REL = Path("by-name/te/terminal-browser/electron-info.json")
FAKE = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
GOT = re.compile(r"got:\s+(sha256-[A-Za-z0-9+/]{43}=)")


def repo_root() -> Path:
    try:
        return Path(
            subprocess.check_output(
                ["git", "rev-parse", "--show-toplevel"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
        )
    except Exception:
        return Path.cwd()


def run(cmd, *, check=True, capture=True):
    return subprocess.run(
        cmd,
        check=check,
        text=True,
        stdout=subprocess.PIPE if capture else None,
        stderr=subprocess.STDOUT if capture else None,
    )


def run_stdout(cmd):
    # Some tools print progress or the command they run to stderr; keep stdout
    # clean for JSON and hash parsing.
    return subprocess.run(
        cmd,
        check=True,
        text=True,
        stdout=subprocess.PIPE,
    ).stdout


def github_archive(owner: str, repo: str, tag: str) -> tuple[str, Path]:
    url = f"https://github.com/{owner}/{repo}/archive/refs/tags/{tag}.tar.gz"
    proc = run(["nix", "store", "prefetch-file", "--json", "--unpack", url])
    data = json.loads(proc.stdout)
    return data["hash"], Path(data["storePath"])


def fetch_text(url: str) -> str:
    return run(["curl", "-fsSL", url]).stdout


def gitiles_text(url: str, rev: str, path: str) -> str:
    data = base64.b64decode(
        fetch_text(f"{url}/+/{rev}/{path}?format=TEXT")
    )
    return data.decode("utf-8")


def host_system() -> str:
    return run(["nix", "eval", "--impure", "--raw", "--expr", "builtins.currentSystem"]).stdout.strip()


def mismatch_hash(attr: str) -> str:
    proc = run(["nix", "build", attr, "--no-link"], check=False)
    match = GOT.search(proc.stdout)
    if not match:
        raise SystemExit(f"could not resolve {attr}:\n{proc.stdout[-2000:]}")
    return match.group(1)


def find_block_end(lines: list[str], start: int) -> int:
    depth = 0
    for index in range(start, len(lines)):
        depth += lines[index].count("{") - lines[index].count("}")
        if index > start and depth <= 0:
            return index
    raise SystemExit(f"unterminated block at line {start + 1}")


def set_block_hash(lines: list[str], start_marker: str, value: str, *, indent: str) -> None:
    for start, line in enumerate(lines):
        if start_marker in line:
            end = find_block_end(lines, start)
            target = f'{indent}hash = "{value}";'
            for index in range(start, end + 1):
                stripped = lines[index].lstrip()
                if stripped.startswith('hash = "') and stripped.endswith('";'):
                    lines[index] = target
                    return
            raise SystemExit(f"no hash in block starting at line {start + 1}")
    raise SystemExit(f"could not find {start_marker}")


def yarn_berry_fetcher(*args: str) -> str:
    # Keep stderr separate: yarn-berry-fetcher writes progress there, while the
    # JSON output and final hash go to stdout.
    return subprocess.run(
        ["yarn-berry-fetcher", *args],
        check=True,
        text=True,
        stdout=subprocess.PIPE,
    ).stdout


def get_electron_yarn_data(tag: str) -> dict:
    with tempfile.TemporaryDirectory() as tmp_dir:
        lock = fetch_text(f"https://raw.githubusercontent.com/electron/electron/{tag}/yarn.lock")
        lock_path = Path(tmp_dir) / "yarn.lock"
        lock_path.write_text(lock)
        missing = json.loads(
            yarn_berry_fetcher("missing-hashes", str(lock_path))
        )
        cmd = ["prefetch", str(lock_path)]
        data: dict = {}
        if missing:
            missing_path = Path(tmp_dir) / "missing-hashes.json"
            missing_path.write_text(json.dumps(missing, indent=2) + "\n")
            cmd.append(str(missing_path))
            data["missing_hashes"] = missing
        data["hash"] = yarn_berry_fetcher(*cmd).strip()
        return data


def get_electron_info(electron_version: str, *, force: bool) -> dict:
    info_path = repo_root() / ELECTRON_INFO_REL
    old = json.loads(info_path.read_text())
    if old.get("version") == electron_version and not force:
        return old

    releases = json.loads(fetch_text("https://releases.electronjs.org/releases.json"))
    record = next(
        (r for r in releases if r["version"] == electron_version),
        None,
    )
    if record is None:
        raise SystemExit(f"electron release {electron_version} not found in releases.json")

    env = os.environ.copy()
    if not env.get("NIX_PATH"):
        raise SystemExit("NIX_PATH must point at nixpkgs for gclient2nix")
    gclient_data = json.loads(
        subprocess.check_output(
            [
                "gclient2nix",
                "generate",
                f"https://github.com/electron/electron@v{electron_version}",
                "--root",
                "src/electron",
            ],
            text=True,
            env=env,
        )
    )
    chromium_tag = gclient_data["src"]["args"]["tag"]

    with tempfile.TemporaryDirectory() as tmp_dir:
        lock_path = Path(tmp_dir) / "package-lock.json"
        lock_path.write_text(
            gitiles_text(
                "https://chromium.googlesource.com/chromium/src.git",
                chromium_tag,
                "third_party/node/package-lock.json",
            )
        )
        chromium_npm_hash = run_stdout(
            ["prefetch-npm-deps", str(lock_path)]
        ).strip()

    electron_yarn_data = get_electron_yarn_data(f"v{electron_version}")

    chromium_deps = gitiles_text(
        "https://chromium.googlesource.com/chromium/src.git",
        chromium_tag,
        "DEPS",
    )
    gn_commit = re.search(
        r"'gn_version':\s*'git_revision:([0-9a-f]{40})'", chromium_deps
    ).group(1)
    gn_data = json.loads(
        fetch_text(f"https://gn.googlesource.com/gn/+/{gn_commit}?format=json").split(")]}'\n")[1]
    )
    gn_time = datetime.strptime(
        gn_data["committer"]["time"], "%a %b %d %H:%M:%S %Y %z"
    )
    gn_version = f"0-unstable-{gn_time.astimezone(UTC).date().isoformat()}"
    gn_hash = run_stdout(
        [
            "nurl",
            "--hash",
            "--expr",
            f'(import <nixpkgs> {{}}).gn.override {{ version = "{gn_version}"; rev = "{gn_commit}"; hash = ""; }}',
        ]
    ).strip()

    return {
        "version": record["version"],
        "modules": record["modules"],
        "chrome": record["chrome"],
        "node": record["node"],
        "deps": gclient_data,
        "chromium": {
            "version": record["chrome"],
            "deps": {
                "gn": {
                    "version": gn_version,
                    "rev": gn_commit,
                    "hash": gn_hash,
                }
            },
        },
        "chromium_npm_hash": chromium_npm_hash,
        "electron_yarn_data": electron_yarn_data,
    }


def main() -> int:
    root = repo_root()
    pkg = root / PKG_REL
    info_path = root / ELECTRON_INFO_REL
    os.chdir(root)
    os.environ.setdefault("UPDATE_NIX_ATTR_PATH", "terminal-browser")
    force = "--force" in sys.argv[1:]
    nix_update_args = [arg for arg in sys.argv[1:] if arg != "--force"]

    status = run(
        [
            "nix-update",
            "--flake",
            "--src-only",
            "--use-github-releases",
            "--version-regex",
            r"^v([0-9.]+)$",
            "terminal-browser",
            *nix_update_args,
        ],
        check=False,
    )
    if status.returncode != 0:
        if status.stdout:
            sys.stderr.write(status.stdout)
        return status.returncode

    lines = pkg.read_text().splitlines()
    version = next(
        line.split('"')[1]
        for line in lines
        if line.startswith('  version = "')
    )
    source_hash, source_root = github_archive("zenbu-labs", "terminal-browser", f"v{version}")
    agent_script = (source_root / "scripts/agent-browser.sh").read_text()
    match = re.search(r'(?m)^REF="([^"]+)"', agent_script)
    if not match:
        raise SystemExit("could not find REF in upstream scripts/agent-browser.sh")
    agent_ref = match.group(1)
    agent_version = agent_ref.removeprefix("v")
    agent_hash, _ = github_archive("vercel-labs", "agent-browser", agent_ref)

    pixel_package = json.loads(
        (source_root / "pixel/packages/pixel/package.json").read_text()
    )
    electron_version = pixel_package["config"]["electron"]

    root_src = next(
        index
        for index, line in enumerate(lines)
        if line.startswith("  src = fetchFromGitHub {")
    )
    for index in range(root_src, find_block_end(lines, root_src) + 1):
        if lines[index].startswith('    hash = "'):
            lines[index] = f'    hash = "{source_hash}";'
            break

    for index, line in enumerate(lines):
        if line.startswith('  agentBrowserPin = "'):
            lines[index] = f'  agentBrowserPin = "{agent_ref}";'
            break

    agent_browser = next(
        index
        for index, line in enumerate(lines)
        if line.startswith("  agentBrowser = rustPlatform.buildRustPackage")
    )
    agent_src = next(
        index
        for index in range(agent_browser, find_block_end(lines, agent_browser) + 1)
        if lines[index].startswith("    src = fetchFromGitHub {")
    )
    for index in range(agent_src, find_block_end(lines, agent_src) + 1):
        if lines[index].startswith('      hash = "'):
            lines[index] = f'      hash = "{agent_hash}";'
            break

    pkg.write_text("\n".join(lines) + "\n")

    # Refresh the from-source Electron/Chromium pins.
    info = get_electron_info(electron_version, force=force)
    info_path.write_text(json.dumps(info, indent=2) + "\n")

    # Resolve each vendor hash against its own fixed-output derivation so one
    # stale hash cannot mask another.
    system = host_system()
    for marker, indent, attr in [
        ("  pnpmDeps = fetchPnpmDeps {", "    ", f".#legacyPackages.{system}.terminal-browser.pnpmDeps"),
        ("    cargoHash =", "    ", f".#legacyPackages.{system}.terminal-browser.agentBrowser.cargoDeps"),
        ("  cargoDeps = rustPlatform.fetchCargoVendor {", "    ", f".#legacyPackages.{system}.terminal-browser.cargoDeps"),
        ("  nativeCargoDeps = rustPlatform.fetchCargoVendor {", "    ", f".#legacyPackages.{system}.terminal-browser.nativeCargoDeps"),
    ]:
        lines = pkg.read_text().splitlines()
        if marker.endswith("{"):
            set_block_hash(lines, marker, FAKE, indent=indent)
        else:
            for index, line in enumerate(lines):
                if line.startswith(marker):
                    lines[index] = f'{indent}cargoHash = "{FAKE}";'
                    break
        pkg.write_text("\n".join(lines) + "\n")
        resolved = mismatch_hash(attr)
        lines = pkg.read_text().splitlines()
        if marker.endswith("{"):
            set_block_hash(lines, marker, resolved, indent=indent)
        else:
            for index, line in enumerate(lines):
                if line.startswith(marker):
                    lines[index] = f'{indent}cargoHash = "{resolved}";'
                    break
        pkg.write_text("\n".join(lines) + "\n")

    print(
        f"terminal-browser {version}, agent-browser {agent_version}, "
        f"Electron {electron_version}: pins updated"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
