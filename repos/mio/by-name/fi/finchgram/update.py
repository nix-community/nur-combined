#!/usr/bin/env python3
"""Update FinchGram and the pinned inputs used to build its source tree.

The app tracks upstream main. FinchGram's own fetch scripts pin TDLib, libmpv,
Skia, and the bundled Google Fonts; those inputs must move with the app source
or the build can silently use an incompatible vendor asset. This script updates
all of them from the same revision, then refreshes the Cargo vendor hash.
"""

import base64
import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

PKG_REL = "by-name/fi/finchgram/package.nix"
ATTR = "finchgram"
REPO = "FinchGram/FinchGram"
RAW = f"https://raw.githubusercontent.com/{REPO}"
API = f"https://api.github.com/repos/{REPO}"
FAKE_HASH = "sha256-" + "A" * 43 + "="
GOT_HASH = re.compile(r"got:\s+(sha256-[A-Za-z0-9+/]{43}=)")
BEGIN_FONTS = "  # BEGIN font-sources\n"
END_FONTS = "  # END font-sources\n"


def repo_root() -> Path:
    try:
        return Path(
            subprocess.check_output(
                ["git", "rev-parse", "--show-toplevel"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
        )
    except (OSError, subprocess.CalledProcessError):
        return Path.cwd()


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def write(path: Path, text: str) -> None:
    path.write_text(text, encoding="utf-8")


def fetch_text(url: str) -> str:
    request = urllib.request.Request(url, headers={"Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read().decode("utf-8")


def fetch_json(url: str) -> dict:
    return json.loads(fetch_text(url))


def sri_from_hex(hash_: str) -> str:
    digest = bytes.fromhex(hash_)
    return "sha256-" + base64.b64encode(digest).decode("ascii")


def shell_value(script: str, name: str) -> str:
    match = re.search(rf'(?m)^{name}="([^"]+)"', script)
    if not match:
        raise SystemExit(f"could not find {name} in the upstream fetch script")
    return match.group(1)


def parse_asset(script: str, kind: str) -> dict[str, str]:
    release = shell_value(script, "RELEASE")
    asset = shell_value(script, "ASSET")
    hash_ = shell_value(script, "SHA256")
    if "PENDING" in hash_:
        raise SystemExit(f"{kind} asset {asset} has an incomplete upstream hash")
    return {
        "name": asset,
        "url": f"https://github.com/{REPO}/releases/download/{release}/{asset}",
        "hash": sri_from_hex(hash_),
    }


def parse_fonts(script: str) -> tuple[str, list[tuple[str, str, str]]]:
    commit = shell_value(script, "COMMIT")
    match = re.search(r'(?m)^FILES="\n(.*?)^"', script, re.S)
    if not match:
        raise SystemExit("could not find FILES in scripts/fetch-fonts.sh")
    files = []
    for line in match.group(1).splitlines():
        if not line.strip():
            continue
        name, path, hash_ = line.split("|")
        files.append((name, path, sri_from_hex(hash_)))
    return commit, files


def render_vendor(name: str, pin: dict[str, str]) -> str:
    return (
        f"  {name} = fetchurl {{\n"
        f'    name = "{pin["name"]}";\n'
        f'    url = "{pin["url"]}";\n'
        f'    hash = "{pin["hash"]}";\n'
        "  };\n"
    )


def render_fonts(commit: str, files: list[tuple[str, str, str]]) -> str:
    lines = [
        BEGIN_FONTS.rstrip("\n"),
        f'  fontCommit = "{commit}";',
        "  fontSources = {",
    ]
    for name, path, hash_ in files:
        url = "https://raw.githubusercontent.com/google/fonts/${fontCommit}/" + path
        lines += [
            f"    {json.dumps(name)} = fetchurl {{",
            f"      url = {json.dumps(url)};",
            f'      hash = "{hash_}";',
            "    };",
        ]
    lines += ["  };", END_FONTS.rstrip("\n")]
    return "\n".join(lines) + "\n"


def replace_vendor(text: str, name: str, pin: dict[str, str]) -> str:
    pattern = re.compile(rf"(?s)  {name} = fetchurl \{{.*?\n  \}};\n")
    updated, count = pattern.subn(render_vendor(name, pin), text, count=1)
    if count != 1:
        raise SystemExit(f"could not find the {name} source block in {PKG_REL}")
    return updated


def replace_fonts(text: str, commit: str, files: list[tuple[str, str, str]]) -> str:
    start = text.index(BEGIN_FONTS)
    end = text.index(END_FONTS, start) + len(END_FONTS)
    return text[:start] + render_fonts(commit, files) + text[end:]


def source_hash(rev: str) -> str:
    base32_hash = subprocess.check_output(
        [
            "nix-prefetch-url",
            "--unpack",
            "--type",
            "sha256",
            f"https://github.com/{REPO}/archive/{rev}.tar.gz",
        ],
        text=True,
    ).strip().splitlines()[0]
    return subprocess.check_output(
        [
            "nix",
            "hash",
            "convert",
            "--to",
            "sri",
            "--hash-algo",
            "sha256",
            base32_hash,
        ],
        text=True,
    ).strip()


def set_cargo_hash(path: Path, text: str, hash_: str) -> str:
    pattern = re.compile(
        r"(?s)(cargoDeps = rustPlatform\.fetchCargoVendor \{.*?"
        r'hash = ")([^"]+)(";)'
    )
    updated, count = pattern.subn(lambda m: m.group(1) + hash_ + m.group(3), text, count=1)
    if count != 1:
        raise SystemExit(f"could not find the Cargo vendor hash in {PKG_REL}")
    write(path, updated)
    return updated


def build(attr: str) -> tuple[bool, str]:
    proc = subprocess.run(
        ["nix", "build", f".#{attr}", "--no-link", "--print-out-paths"],
        text=True,
        capture_output=True,
        check=False,
    )
    return proc.returncode == 0, proc.stdout + proc.stderr


def refresh_cargo_hash(path: Path, text: str) -> str:
    text = set_cargo_hash(path, text, FAKE_HASH)
    ok, output = build(f"{ATTR}.cargoDeps")
    if ok:
        return text
    match = GOT_HASH.search(output)
    if not match:
        tail = "\n".join(line for line in output.splitlines() if line.strip())[-5000:]
        raise SystemExit(f"could not calculate the Cargo vendor hash:\n{tail}")
    text = set_cargo_hash(path, text, match.group(1))
    ok, output = build(f"{ATTR}.cargoDeps")
    if not ok:
        tail = "\n".join(line for line in output.splitlines() if line.strip())[-5000:]
        raise SystemExit(f"Cargo dependencies did not build after updating the hash:\n{tail}")
    return text


def main() -> None:
    root = repo_root()
    pkg_path = root / PKG_REL
    text = read(pkg_path)

    commit = fetch_json(f"{API}/commits/main")
    rev = commit["sha"]
    date = commit["commit"]["committer"]["date"][:10]
    cargo_toml = fetch_text(f"{RAW}/{rev}/Cargo.toml")
    cargo_version = re.search(r'(?m)^version = "([^"]+)"', cargo_toml).group(1)
    version = f"{cargo_version}-unstable-{date}"

    tdlib = parse_asset(fetch_text(f"{RAW}/{rev}/scripts/fetch-tdlib.sh"), "TDLib")
    mpv = parse_asset(fetch_text(f"{RAW}/{rev}/scripts/fetch-mpv.sh"), "libmpv")
    skia = parse_asset(fetch_text(f"{RAW}/{rev}/scripts/fetch-skia.sh"), "Skia")
    font_commit, font_files = parse_fonts(fetch_text(f"{RAW}/{rev}/scripts/fetch-fonts.sh"))
    src_hash = source_hash(rev)

    text = re.sub(r'(?m)(  version = ")[^"]+(";)', rf'\g<1>{version}\g<2>', text, count=1)
    text = re.sub(r'(?m)(  rev = ")[0-9a-f]{40}(";)', rf'\g<1>{rev}\g<2>', text, count=1)
    text = re.sub(
        r'(?s)(src = fetchFromGitHub \{.*?\n    hash = ")([^"]+)(";)',
        lambda m: m.group(1) + src_hash + m.group(3),
        text,
        count=1,
    )
    text = replace_vendor(text, "tdlib", tdlib)
    text = replace_vendor(text, "mpv", mpv)
    text = replace_vendor(text, "skia", skia)
    text = replace_fonts(text, font_commit, font_files)
    write(pkg_path, text)

    print(f"FinchGram {version} ({rev})")
    print("refreshing the Cargo vendor hash")
    text = refresh_cargo_hash(pkg_path, text)
    write(pkg_path, text)

    subprocess.run(["nixfmt", str(pkg_path)], check=True)
    print(f"updated {PKG_REL}")
    print(f"verify with: nix build .#{ATTR}")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(130)
