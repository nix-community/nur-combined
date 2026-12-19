#!/usr/bin/env python3
"""Filter the production lock to keep only needed x86_64-linux/glibc optional packages."""

import json
from pathlib import Path

path = Path(__file__).with_name("package-lock.json")
lock = json.loads(path.read_text())
packages = lock["packages"]

EXCLUDED_OPTIONAL_PACKAGES = {
    # Bundled Claude Code binary (~164 MB tarball / ~355 MB unpacked); Paseo resolves `claude` from PATH instead.
    "@anthropic-ai/claude-agent-sdk-linux-x64",
    # Local speech (STT/TTS/VAD) native runtime; loaded lazily only when local speech is enabled.
    "sherpa-onnx-linux-x64",
}


def package_name(path_key):
    return path_key.rsplit("node_modules/", 1)[-1] if "node_modules/" in path_key else path_key


def supports(values, target):
    return not values or (
        f"!{target}" not in values
        and (not any(not value.startswith("!") for value in values) or target in values or "any" in values)
    )


removed = {
    name
    for name, package in packages.items()
    if package.get("optional")
    and (
        package_name(name) in EXCLUDED_OPTIONAL_PACKAGES
        or not supports(package.get("os"), "linux")
        or not supports(package.get("cpu"), "x64")
        or not supports(package.get("libc"), "glibc")
    )
}
removed |= {
    name for name in packages if any(name.startswith(parent + "/") for parent in removed)
}


def resolve(parent, dependency):
    while True:
        candidate = (parent + "/" if parent else "") + "node_modules/" + dependency
        if candidate in packages:
            return candidate
        if not parent:
            return None
        parent = parent.rsplit("/node_modules/", 1)[0] if "/node_modules/" in parent else ""


for name, package in packages.items():
    optional = package.get("optionalDependencies", {})
    for dependency in list(optional):
        if resolve(name, dependency) in removed:
            del optional[dependency]
    if "resolved" in package:
        package["resolved"] = package["resolved"].replace(
            "https://registry.npmmirror.com/", "https://registry.npmjs.org/"
        )

lock["packages"] = {name: package for name, package in packages.items() if name not in removed}
path.write_text(json.dumps(lock, indent=2) + "\n")
print(f"Removed {len(removed)} optional packages")
