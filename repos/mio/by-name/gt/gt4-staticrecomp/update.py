#!/usr/bin/env python3
import json
import os
import re
import subprocess
import urllib.parse
import urllib.request
from pathlib import Path


OWNER = "moesuito"
REPO = "gt4-staticrecomp"
API = f"https://api.github.com/repos/{OWNER}/{REPO}"
PACKAGE = Path(os.environ["GT4_STATICRECOMP_PACKAGE"])


def github(path):
    request = urllib.request.Request(
        f"{API}{path}",
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "nurpkgs-gt4-staticrecomp-updater",
        },
    )
    with urllib.request.urlopen(request) as response:
        return json.load(response)


def sri_hash(url, unpack=False):
    command = ["nix-prefetch-url"]
    if unpack:
        command.append("--unpack")
    command.extend(["--type", "sha256", url])
    base32 = subprocess.run(
        command, check=True, capture_output=True, text=True
    ).stdout.splitlines()[-1]
    return subprocess.run(
        ["nix", "hash", "convert", "--to", "sri", "--hash-algo", "sha256", base32],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.strip()


def source_url(rev):
    return f"https://github.com/{OWNER}/{REPO}/archive/{rev}.tar.gz"


def release_asset(release, suffix):
    for asset in release["assets"]:
        if asset["name"].endswith(suffix):
            return asset
    raise SystemExit(f"{release['tag_name']}: no asset ending in {suffix!r}")


def pin_block(variant, version, rev, source_hash, asset):
    name = asset["name"]
    url = asset["browser_download_url"]
    asset_hash = sri_hash(url)
    comment = ""
    if variant == "latest":
        comment = """      # Upstream does not publish a portable executable for main's tip. The
      # newest published beta payload is still the runnable Windows build; the
      # source revision above keeps the variant identity and update pin exact.
"""
    return f"""      version = "{version}";
      rev = "{rev}";
      src = fetchFromGitHub {{
        owner = "{OWNER}";
        repo = "{REPO}";
        inherit (variants.{variant}) rev;
        hash = "{source_hash}";
      }};
{comment}      release = fetchurl {{
        name = "{name}";
        url = "{url}";
        hash = "{asset_hash}";
      }};
"""


def replace_pins(text, variant, body):
    begin = f"      # BEGIN update pins: {variant}\n"
    end = f"      # END update pins: {variant}"
    pattern = re.compile(
        rf"({re.escape(begin)})(.*?)({re.escape(end)})",
        re.DOTALL,
    )
    updated, count = pattern.subn(lambda match: match.group(1) + body + match.group(3), text)
    if count != 1:
        raise SystemExit(f"package.nix: expected one {variant!r} update-pin block")
    return updated


def main():
    releases = github("/releases?per_page=30")
    stable = next(
        release
        for release in releases
        if not release["draft"] and not release["prerelease"]
    )
    stable_tag = stable["tag_name"]
    stable_version = stable_tag.removeprefix("v")
    stable_commit = github(f"/commits/{urllib.parse.quote(stable_tag)}")["sha"]
    stable_source_hash = sri_hash(source_url(stable_commit), unpack=True)
    stable_setup = release_asset(stable, "-Setup-" + stable_version + ".exe")

    latest_commit = github("/commits/main")
    latest_rev = latest_commit["sha"]
    latest_date = latest_commit["commit"]["author"]["date"][:10]
    latest_source_hash = sri_hash(source_url(latest_rev), unpack=True)
    beta = next(
        release
        for release in releases
        if release["prerelease"] and any(
            asset["name"].endswith("-portable.zip") for asset in release["assets"]
        )
    )
    beta_base = re.match(r"v([0-9.]+)(?:-.*)?$", beta["tag_name"])
    if beta_base is None:
        raise SystemExit(f"{beta['tag_name']}: cannot derive a base version")
    latest_version = f"{beta_base.group(1)}-unstable-{latest_date}"
    beta_portable = release_asset(beta, "-portable.zip")

    text = PACKAGE.read_text()
    text = replace_pins(
        text,
        "stable",
        pin_block(
            "stable",
            stable_version,
            stable_commit,
            stable_source_hash,
            stable_setup,
        ),
    )
    text = replace_pins(
        text,
        "latest",
        pin_block(
            "latest",
            latest_version,
            latest_rev,
            latest_source_hash,
            beta_portable,
        ),
    )
    PACKAGE.write_text(text)


if __name__ == "__main__":
    main()
