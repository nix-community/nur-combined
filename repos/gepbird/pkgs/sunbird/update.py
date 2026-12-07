#!/usr/bin/env nix-shell
#! nix-shell -i python3 -p python3

import base64
import gzip
import hashlib
import json
import re
import zlib
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import urljoin
from urllib.request import Request, urlopen

PHOENIX_MANIFEST = "https://update.sunbird.tools/discord.json"
ASSETS = "https://assets.sunbird.tools"
LOADER = "libphoenix-linux-x86_64.so"
SOURCE = f"{ASSETS}/plugins/{LOADER}"
WAYBACK = "https://web.archive.org"
CAPTURE = rf"{re.escape(WAYBACK)}/web/(\d{{14}})[a-z_]*/{re.escape(SOURCE)}"


def open_sunbird(url, timeout):
    # Sunbird's hosts reject urllib's default user agent.
    return urlopen(Request(url, headers={"User-Agent": "Mozilla/5.0"}), timeout=timeout)


def update_phoenix(original):
    with open_sunbird(PHOENIX_MANIFEST, timeout=30) as response:
        build = json.load(response)["distros"]["linux-x86_64"]
    url, version, checksum = (build[key] for key in ("url", "version", "sha256"))
    if not (
        re.fullmatch(r"https://[a-z]+\.dl2\.discordapp\.net/distro/phoenix/[a-z]+/linux/x64/[0-9.]+/full\.distro", url)
        and re.fullmatch(r"[0-9]+(?:\.[0-9]+)+", version)
        and re.fullmatch(r"[0-9a-f]{64}", checksum)
    ):
        raise SystemExit("Invalid Phoenix Linux x64 build in Sunbird's manifest.")
    app_hash = "sha256-" + base64.b64encode(bytes.fromhex(checksum)).decode()

    version_field = re.search(r'^  version = "([^"]+)";$', original, re.MULTILINE)
    source = re.search(
        r'  src = fetchurl \{\n'
        r'    url = "([^"]+)";\n'
        r'    hash = "([^"]+)";\n'
        r'  \};',
        original,
    )
    if version_field is None or source is None:
        raise SystemExit("Could not find the Phoenix version and source in default.nix.")
    if version == version_field[1] and (url, app_hash) == source.groups():
        print("Phoenix is up to date.")
        return original

    print(f"Verifying Phoenix {version}...", flush=True)
    with urlopen(url, timeout=120) as response:
        digest = hashlib.file_digest(response, "sha256").hexdigest()
    if digest != checksum:
        raise SystemExit("Phoenix download SHA-256 differs from Sunbird's manifest.")

    updated = original[:source.start(2)] + app_hash + original[source.end(2):]
    updated = updated[:source.start(1)] + url + updated[source.end(1):]
    return updated[:version_field.start(1)] + version + updated[version_field.end(1):]


def update_loader(original):
    block = re.search(
        r'  loader = fetchurl \{\n'
        r'    name = "[^"]+";\n'
        r'    url = "([^"]+)";\n'
        r'    hash = "([^"]+)";\n'
        r'(?:    curlOpts = "--compressed";\n)?'
        r'  \};',
        original,
    )
    if block is None:
        raise SystemExit("Could not find the loader fetchurl in default.nix.")
    current_url, current_hash = block.groups()
    with open_sunbird(SOURCE, timeout=60) as response:
        loader = response.read()
    digest = base64.b64encode(hashlib.sha256(loader).digest()).decode()
    loader_hash = f"sha256-{digest}"
    if loader_hash == current_hash and re.fullmatch(CAPTURE, current_url):
        print("Sunbird loader is up to date.")
        return original

    with open_sunbird(f"{ASSETS}/version.json", timeout=30) as response:
        manifest = json.load(response)
    version = manifest["loader"]
    if not re.fullmatch(r"[0-9.]+-[0-9a-f]+", version):
        raise SystemExit(f"Unexpected loader version: {version!r}")
    if zlib.crc32(loader) != manifest["loader_crcs"][LOADER]:
        raise SystemExit("Loader and manifest checksums differ. Retry after upstream finishes deploying.")

    print(f"Archiving Sunbird loader {version} with the Wayback Machine...", flush=True)
    with urlopen(f"{WAYBACK}/save/{SOURCE}", timeout=300) as response:
        locations = [response.geturl(), response.headers.get("Content-Location", "")]
    for location in locations:
        capture = re.fullmatch(CAPTURE, urljoin(WAYBACK, location))
        if capture:
            break
    else:
        raise SystemExit("Wayback did not return a timestamped loader snapshot.")

    archived_url = f"{WAYBACK}/web/{capture[1]}id_/{SOURCE}"
    with urlopen(archived_url, timeout=60) as response:
        archived_loader = response.read()
        if response.headers.get("Content-Encoding") == "gzip":
            archived_loader = gzip.decompress(archived_loader)
        if response.geturl() != archived_url or archived_loader != loader:
            raise SystemExit("Wayback replay did not return the exact loader. Retry once the snapshot is available.")

    replacement = (
        '  loader = fetchurl {\n'
        f'    name = "libphoenix-{version}.so";\n'
        f'    url = "{archived_url}";\n'
        f'    hash = "{loader_hash}";\n'
        '    curlOpts = "--compressed";\n'
        '  };'
    )
    return original[:block.start()] + replacement + original[block.end():]


def update():
    package = Path.cwd() / "pkgs/sunbird/default.nix"
    original = package.read_text()
    updated = update_loader(update_phoenix(original))
    if updated != original:
        package.write_text(updated)
        print("Updated Sunbird pins in default.nix.")


if __name__ == "__main__":
    try:
        update()
    except HTTPError as error:
        raise SystemExit(f"Sunbird update failed fetching {error.url}: {error}") from error
    except (URLError, TimeoutError) as error:
        raise SystemExit(f"Sunbird update failed: {error}") from error
