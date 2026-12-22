#!/usr/bin/env python3
"""Update Magnitude to its latest CLI release and refresh all source pins."""

import datetime
from pathlib import Path
import re
import subprocess
import sys
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

OWNER = "magnitudedev"
REPO = "magnitude"
PACKAGE = Path("by-name/ma/magnitude/package.nix")
FLAKE_ATTR = ".#legacyPackages.{system}.magnitude.deps"


def run(*args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(args, text=True, capture_output=True, check=check)


def latest_cli_release() -> tuple[str, str, str]:
    atom = {"atom": "http://www.w3.org/2005/Atom"}
    url = f"https://github.com/{OWNER}/{REPO}/releases.atom"
    with urllib.request.urlopen(url, timeout=60) as response:
        feed = ET.fromstring(response.read())
    for entry in feed.findall("atom:entry", atom):
        link = entry.find("atom:link[@rel='alternate']", atom)
        if link is None:
            continue
        tag = urllib.parse.unquote(link.attrib["href"].split("/releases/tag/", 1)[-1])
        match = re.fullmatch(r"@magnitudedev/cli@(\d+\.\d+\.\d+)", tag)
        if match:
            updated = entry.findtext("atom:updated", namespaces=atom)
            if not updated:
                raise RuntimeError(f"Release {tag} has no date")
            date = datetime.datetime.fromisoformat(updated).date().isoformat()
            return tag, match.group(1), date
    raise RuntimeError("No Magnitude CLI release was found")


def hash_archive(url: str) -> str:
    raw_hash = run("nix-prefetch-url", "--unpack", url).stdout.splitlines()[0]
    return run(
        "nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw_hash
    ).stdout.strip()


def refresh_dependency_hash(package: Path, system: str) -> None:
    result = run("nix", "build", FLAKE_ATTR.format(system=system), "--no-link", check=False)
    if result.returncode == 0:
        return
    match = re.search(r"got:\s*(sha256-[A-Za-z0-9+/=]+)", result.stderr)
    if not match:
        raise RuntimeError(result.stderr)

    content = package.read_text(encoding="utf-8")
    content, count = re.subn(
        r'(?m)^(    outputHash = )"[^"]+";',
        rf'\g<1>"{match.group(1)}";',
        content,
        count=1,
    )
    if count != 1:
        raise RuntimeError("Could not find the Bun dependency outputHash")
    package.write_text(content, encoding="utf-8")


def main() -> int:
    package = Path(run("git", "rev-parse", "--show-toplevel").stdout.strip()) / PACKAGE

    tag, version, published = latest_cli_release()
    # Hash the immutable commit archive, while keeping the package rev pinned to
    # the human-readable release tag.
    tag_ref = f"refs/tags/{tag}"
    remote = run(
        "git",
        "ls-remote",
        f"https://github.com/{OWNER}/{REPO}.git",
        tag_ref,
        f"{tag_ref}^{{}}",
    ).stdout
    refs = {line.split()[1]: line.split()[0] for line in remote.splitlines()}
    revision = refs.get(f"{tag_ref}^{{}}", refs.get(tag_ref))
    if revision is None:
        raise RuntimeError(f"Could not resolve release tag {tag}")
    source_hash = hash_archive(
        f"https://github.com/{OWNER}/{REPO}/archive/{revision}.tar.gz"
    )

    content = package.read_text(encoding="utf-8")
    substitutions = (
        (r'(?m)^(  version = )"[^"]+";', rf'\g<1>"{version}-unstable-{published}";'),
        (r'(?m)^(  upstreamVersion = )"[^"]+";', rf'\g<1>"{version}";'),
        (r'(?m)^(    rev = )"[^"]+";', rf'\g<1>"{tag}";'),
        (r'(?m)^(    hash = )"[^"]+";', rf'\g<1>"{source_hash}";'),
        (r'(?m)^    "\$out/bin/magnitude" --version \| grep -Fx "[^"]+"$',
         f'    "$out/bin/magnitude" --version | grep -Fx "{version}"'),
    )
    for pattern, replacement in substitutions:
        content, count = re.subn(pattern, replacement, content, count=1)
        if count != 1:
            raise RuntimeError(f"Could not update package field matching {pattern}")
    package.write_text(content, encoding="utf-8")

    system = run("nix", "eval", "--impure", "--raw", "--expr", "builtins.currentSystem").stdout.strip()
    refresh_dependency_hash(package, system)
    print(f"Updated Magnitude to {version} ({tag}, {revision})")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        print(f"update-magnitude: {error}", file=sys.stderr)
        sys.exit(1)
