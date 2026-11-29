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
from urllib.request import urlopen

ASSETS = "https://assets.sunbird.tools"
LOADER = "libphoenix-linux-x86_64.so"
SOURCE = f"{ASSETS}/plugins/{LOADER}"
WAYBACK = "https://web.archive.org"
CAPTURE = rf"{re.escape(WAYBACK)}/web/(\d{{14}})[a-z_]*/{re.escape(SOURCE)}"


def update():
    package = Path(__file__).with_name("default.nix")
    original = package.read_text()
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
    with urlopen(SOURCE, timeout=60) as response:
        loader = response.read()
    digest = base64.b64encode(hashlib.sha256(loader).digest()).decode()
    loader_hash = f"sha256-{digest}"
    if loader_hash == current_hash and re.fullmatch(CAPTURE, current_url):
        print("Sunbird loader is up to date.")
        return

    with urlopen(f"{ASSETS}/version.json", timeout=30) as response:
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
    package.write_text(original[:block.start()] + replacement + original[block.end():])
    print(f"Pinned Sunbird loader {version} to {archived_url}")


if __name__ == "__main__":
    try:
        update()
    except (HTTPError, URLError, TimeoutError) as error:
        raise SystemExit(f"Sunbird loader update failed: {error}") from error
