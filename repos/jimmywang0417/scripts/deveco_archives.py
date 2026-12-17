"""Review-gated updates for Huawei downloads, which have no anonymous index."""

import base64
import hashlib
import json
import os
from pathlib import Path
import re
import tempfile
from zipfile import ZipFile

from deveco_cli import REGISTRY, stable_release, validate_source
from deveco_plugins import ASCF, CODE, LANCEDB, PLUGINS, verify_plugin

CLT = "deveco-command-line-tools"
STUDIO = "deveco-studio"
REPO = "ohpm-repo"
VERSION = r"([0-9]+(?:\.[0-9]+){3})"
FILENAMES = {
    CLT: re.compile(r"commandline-tools-linux-x64-" + VERSION + r"\.zip"),
    STUDIO: re.compile(r"devecostudio-mac-(?:x64-)?" + VERSION + r"\.zip", re.I),
    REPO: re.compile("ohpm-repo-" + VERSION + r"\.zip"),
    ASCF: re.compile("ascf-plugin-" + VERSION + r"\.zip"),
    CODE: re.compile("deveco-code-plugin-" + VERSION + r"\.zip"),
}


def version_key(version):
    return tuple(int(part) for part in version.split("."))


def lancedb_pin(version, current):
    if current and current["version"] == version:
        return current
    package = stable_release(f"{REGISTRY}/{LANCEDB}/{version}")
    dist = package["dist"]
    if (package["name"] != LANCEDB or package["version"] != version
            or package["os"] != ["linux"] or package["cpu"] != ["x64"]
            or package["main"] != "lancedb.linux-x64-gnu.node" or package.get("scripts")
            or package["license"] not in ("Apache 2.0", "Apache-2.0")):
        raise SystemExit("review the LanceDB native dependency")
    validate_source(LANCEDB, version, dist["tarball"], dist["integrity"])
    return {"version": version, "hash": dist["integrity"]}


def archive_pin(name, archive, version, current):
    checksum = archive.with_name(archive.name + ".sha256")
    if not checksum.is_file() or checksum.stat().st_size > 512:
        raise SystemExit(f"{archive.name}: supply Huawei's SHA-256 in {checksum.name}")
    line = checksum.read_text().strip()
    match = re.fullmatch(r"([0-9a-fA-F]{64})(?:\s+\*?" + re.escape(archive.name) + ")?", line)
    if not match:
        raise SystemExit(f"{archive.name}: invalid checksum file")
    with archive.open("rb") as source:
        digest = hashlib.file_digest(source, "sha256").digest()
    if digest.hex() != match[1].lower():
        raise SystemExit(f"{archive.name}: SHA-256 mismatch")
    pin = {"version": version, "name": archive.name, "hash": "sha256-" + base64.b64encode(digest).decode()}
    with ZipFile(archive) as z:
        if name in PLUGINS:
            native = verify_plugin(z, name, version)
            if native:
                pin["lancedb"] = lancedb_pin(native, current.get("lancedb"))
        elif name == STUDIO:
            if len([x for x in z.namelist() if x.lower().endswith(".dmg")]) != 1:
                raise SystemExit("expected a single Studio DMG")
        else:
            key = "command-line-tools/version.txt" if name == CLT else "package.json"
            if z.namelist().count(key) != 1 or z.getinfo(key).file_size > 65536:
                raise SystemExit(f"{archive.name}: missing or ambiguous metadata")
            metadata = z.read(key).decode()
            if name == CLT:
                if f"# Version: {version}" not in metadata.splitlines() or \
                        "command-line-tools/sdk/default/sdk-pkg.json" not in z.namelist():
                    raise SystemExit("unexpected Command Line Tools version or SDK layout")
            else:
                info = json.loads(metadata)
                if info.get("name") != "@ohos/ohpm-repo" or info.get("version") != version.rsplit(".", 1)[0]:
                    raise SystemExit("unexpected ohpm-repo package or version")
    return pin


def update_archives(item, path, release_version, *, check=False):
    """Only Studio and CLT share a release. The registry and plugins update independently."""
    pins = json.loads(path.read_text())
    name = item["attribute"]
    names = [CLT, STUDIO] if name in (CLT, STUDIO) else [name]
    current = pins[name]["version"]
    location = os.environ.get("DEVECO_ARCHIVE_DIR")
    if not location:
        if name not in (CLT, STUDIO):
            print(f"{name}: {current} (local archives only)")
        else:
            latest = release_version(item["owner"], item["repo"])
            print(f"{name}: {current} -> {latest} (archive verification required for changes)")
        return False

    files = list(Path(location).glob("*.zip"))
    candidates = {}
    for component in names:
        for file in files:
            match = FILENAMES[component].fullmatch(file.name)
            if match:
                assets = candidates.setdefault(match[1], {})
                if component in assets:
                    raise SystemExit(f"{component}: duplicate archive for {match[1]}")
                assets[component] = file
    if not candidates:
        raise SystemExit(f"{name}: no matching ZIP in DEVECO_ARCHIVE_DIR")
    latest = max(candidates, key=version_key)
    print(f"{name}: {current} -> {latest}")
    if version_key(latest) < version_key(current) or set(candidates[latest]) != set(names):
        raise SystemExit(f"{name}: refusing incomplete or older release")
    if check:
        return False
    verified = {key: archive_pin(key, candidates[latest][key], latest, pins[key]) for key in names}
    if latest == current:
        if any(pins[key] != verified[key] for key in names):
            raise SystemExit(f"{name}: archive changed without a version bump")
        return False
    pins.update(verified)
    with tempfile.TemporaryDirectory(dir=path.parent) as work:
        staged = Path(work) / path.name
        staged.write_text(json.dumps(pins, indent=2) + "\n")
        staged.replace(path)
    return True
