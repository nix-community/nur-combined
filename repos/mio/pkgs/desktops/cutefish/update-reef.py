#!/usr/bin/env python3
"""Refresh the Reef and WebKit binary pins for both architectures."""

import base64
import gzip
import json
import re
import subprocess
from pathlib import Path


def read_package(name, archive, arch):
    base = f"https://download.cutefish.org/{archive}"
    index = f"{base}/dists/trixie-nightly/main/binary-{arch}/Packages.gz"
    compressed = subprocess.check_output(["curl", "-fsSL", "--max-time", "30", index])
    records = gzip.decompress(compressed).decode().split("\n\n")
    record = next(
        record for record in records if record.startswith(f"Package: cutefish-{name}\n")
    )
    fields = dict(
        line.split(": ", 1)
        for line in record.splitlines()
        if ": " in line and not line.startswith(" ")
    )
    version = fields["Version"]
    release, year, month, day = re.match(
        r"(\d+(?:\.\d+)*)~git(\d{4})(\d{2})(\d{2})", version
    ).groups()
    digest = base64.b64encode(bytes.fromhex(fields["SHA256"])).decode()
    return version, {
        "version": f"{release}-unstable-{year}-{month}-{day}",
        "url": f"{base}/{fields['Filename']}",
        "hash": f"sha256-{digest}",
    }


def main():
    pins = {}
    for name, archive in (("reef", "reef"), ("webkit", "debian")):
        packages = {arch: read_package(name, archive, arch) for arch in ("amd64", "arm64")}
        if len({version for version, _ in packages.values()}) != 1:
            raise RuntimeError(f"Cutefish {name} archive architectures are out of sync")
        pins[name] = {arch: pin for arch, (_, pin) in packages.items()}

    root = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
    path = root / "pkgs/desktops/cutefish/reef-sources.json"
    path.write_text(json.dumps(pins, indent=2) + "\n")


if __name__ == "__main__":
    main()
