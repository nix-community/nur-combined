"""Pin the matching Hypium and xDevice wheels published by Huawei Cloud."""

from __future__ import annotations

import base64
import json
from pathlib import Path
import re
import urllib.request


BASE = "https://mirrors.huaweicloud.com/repository/pypi"
WHEELS = ("hypium", "xdevice", "xdevice-devicetest", "xdevice-ohos")


def wheel_index(name: str) -> dict[str, str]:
    # Only Huawei's distribution directories are authoritative. The same
    # indexes also contain mirrored PyPI projects and source distributions.
    url = f"{BASE}/simple/{name}/"
    with urllib.request.urlopen(url, timeout=30) as response:
        page = response.read(1024 * 1024)
        if len(page) >= 1024 * 1024 or response.geturl() != url:
            raise SystemExit(f"{name}: unexpected wheel index")
    filename = name.replace("-", "_")
    pattern = (
        rf'href="\.\./\.\./{name}/([0-9]+(?:\.[0-9]+){{3}})/'
        rf'{filename}-\1-py3-none-any\.whl#sha256=([0-9a-f]{{64}})"'
    )
    hashes = {}
    for version, digest in re.findall(pattern, page.decode()):
        if version in hashes:
            raise SystemExit(f"{name}: duplicate release {version}")
        hashes[version] = "sha256-" + base64.b64encode(bytes.fromhex(digest)).decode()
    if not hashes:
        raise SystemExit(f"{name}: no Huawei universal wheels with SHA-256")
    return hashes


def update_hypium(path: Path, prefetch_url, *, check: bool = False) -> bool:
    pin = json.loads(path.read_text())
    current = pin["version"]
    indexes = {name: wheel_index(name) for name in WHEELS}

    def parts(version):
        return tuple(map(int, version.split(".")))

    version = max(indexes["hypium"], key=parts)
    print(f"deveco-testing-hypium: {current} -> {version}")
    if parts(version) < parts(current):
        raise SystemExit("refusing a Hypium downgrade")
    if not all(version in releases for releases in indexes.values()):
        raise SystemExit(f"incomplete Hypium and xDevice release {version}")
    hashes = {name: releases[version] for name, releases in indexes.items()}
    if current == version:
        if hashes != pin["hashes"]:
            raise SystemExit("Hypium wheel hashes changed without a version bump")
        return False
    if check:
        return False

    for name, digest in hashes.items():
        filename = f"{name.replace('-', '_')}-{version}-py3-none-any.whl"
        if prefetch_url(f"{BASE}/{name}/{version}/{filename}") != digest:
            raise SystemExit(f"{name}: downloaded wheel failed SHA-256 verification")
    path.write_text(json.dumps({"version": version, "hashes": hashes}, indent=2) + "\n")
    return True
