#!/usr/bin/env python3
"""Update terminal-browser and the pins that must move with it.

terminal-browser pins agent-browser in scripts/agent-browser.sh, requires a
specific patched Electron release in pixel/packages/pixel/package.json, and
ships two independent Cargo crates (pixel/engine and native). Keep the main
source, pnpm dependencies, agent-browser, patched Electron, and vendor hashes
in sync.
"""

import base64
import json
import os
import re
import subprocess
import sys
from pathlib import Path

PKG_REL = Path("by-name/te/terminal-browser-bin/package.nix")
ELECTRON_REL = Path("by-name/te/terminal-browser-bin/electron.nix")
ELECTRON_MIRROR = "https://github.com/zenbu-labs/terminal-browser/releases/download"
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


def github_archive(owner: str, repo: str, tag: str) -> tuple[str, Path]:
    url = f"https://github.com/{owner}/{repo}/archive/refs/tags/{tag}.tar.gz"
    proc = run(["nix", "store", "prefetch-file", "--json", "--unpack", url])
    data = json.loads(proc.stdout)
    return data["hash"], Path(data["storePath"])


def fetch_text(url: str) -> str:
    proc = run(["curl", "-fsSL", url])
    return proc.stdout


def hex_to_sri(value: str) -> str:
    return "sha256-" + base64.b64encode(bytes.fromhex(value)).decode("ascii")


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


def set_electron_hash(lines: list[str], system: str, tag: str, value: str) -> None:
    for index, line in enumerate(lines):
        if line != f"    {system} = {{":
            continue
        for cursor in range(index + 1, min(index + 6, len(lines))):
            if lines[cursor] == f'      tag = "{tag}";':
                for target in range(cursor + 1, min(index + 6, len(lines))):
                    if lines[target].startswith('      hash = "'):
                        lines[target] = f'      hash = "{value}";'
                        return
        raise SystemExit(f"could not find hash for Electron {system} ({tag})")
    raise SystemExit(f"could not find Electron platform {system}")


def main() -> int:
    root = repo_root()
    pkg = root / PKG_REL
    electron_pkg = root / ELECTRON_REL
    os.chdir(root)
    os.environ.setdefault("UPDATE_NIX_ATTR_PATH", "terminal-browser-bin")

    status = run(
        [
            "nix-update",
            "--flake",
            "--src-only",
            "--use-github-releases",
            "--version-regex",
            r"^v([0-9.]+)$",
            "terminal-browser-bin",
            *sys.argv[1:],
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

    # Refresh the patched Electron release pin and all four published archives.
    lines = electron_pkg.read_text().splitlines()
    for index, line in enumerate(lines):
        if line.startswith('  version = "'):
            lines[index] = f'  version = "{electron_version}";'
            break

    shasums_url = f"{ELECTRON_MIRROR}/electron-v{electron_version}/SHASUMS256.txt"
    shasums = {}
    for line in fetch_text(shasums_url).splitlines():
        columns = line.split()
        if len(columns) == 2:
            shasums[columns[1].removeprefix("*")] = columns[0]

    for system, tag in {
        "x86_64-linux": "linux-x64",
        "aarch64-linux": "linux-arm64",
        "x86_64-darwin": "darwin-x64",
        "aarch64-darwin": "darwin-arm64",
    }.items():
        asset = f"electron-v{electron_version}-{tag}.zip"
        if asset not in shasums:
            raise SystemExit(f"{asset} missing from {shasums_url}")
        set_electron_hash(lines, system, tag, hex_to_sri(shasums[asset]))

    electron_pkg.write_text("\n".join(lines) + "\n")

    # Resolve each vendor hash against its own fixed-output derivation so one
    # stale hash cannot mask another.
    system = host_system()
    for marker, indent, attr in [
        ("  pnpmDeps = fetchPnpmDeps {", "    ", f".#legacyPackages.{system}.terminal-browser-bin.pnpmDeps"),
        ("    cargoHash =", "    ", f".#legacyPackages.{system}.terminal-browser-bin.agentBrowser.cargoDeps"),
        ("  cargoDeps = rustPlatform.fetchCargoVendor {", "    ", f".#legacyPackages.{system}.terminal-browser-bin.cargoDeps"),
        ("  nativeCargoDeps = rustPlatform.fetchCargoVendor {", "    ", f".#legacyPackages.{system}.terminal-browser-bin.nativeCargoDeps"),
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
