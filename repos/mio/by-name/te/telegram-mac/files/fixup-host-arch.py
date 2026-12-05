#!/usr/bin/env python3
"""Limit Telegram's embedded Rust XCFramework scripts to the Nix host slice."""

import re
import sys
from pathlib import Path

rust_target = sys.argv[1]
arch_targets = {
    "aarch64-apple-darwin": ("arm64", "aarch64-apple-darwin", "11.0"),
    "x86_64-apple-darwin": ("x86_64", "x86_64-apple-darwin", "10.13"),
}
arch, _, _ = arch_targets[rust_target]


def host_builds(path: str) -> str:
    text = Path(path).read_text()
    build_lines = re.findall(r"(?m)^build (?:aarch64|x86_64)-apple-darwin [^\n]+$", text)
    if len(build_lines) != 2:
        raise SystemExit(f"expected two architecture build lines in {path}, got {build_lines!r}")
    selected = f"build {rust_target} 12.0 {arch}"
    kept = False
    output = []
    for line in text.splitlines():
        if line.startswith("build ") and ("aarch64-apple-darwin" in line or "x86_64-apple-darwin" in line):
            if rust_target in line:
                output.append(selected)
                kept = True
            continue
        output.append(line)
    if not kept:
        raise SystemExit(f"host architecture build line not found in {path}")
    Path(path).write_text("\n".join(output) + "\n")
    return "\n".join(output)


def replace_lipo(text: str, pattern: str, replacement: str, path: str) -> str:
    result, count = re.subn(pattern, replacement, text, count=1, flags=re.MULTILINE | re.DOTALL)
    if count != 1:
        raise SystemExit(f"expected one universal archive command in {path}, found {count}")
    Path(path).write_text(result)
    return result


nova = "submodules/nova/safe/embed/build-xcframework.sh"
text = host_builds(nova)
replace_lipo(
    text,
    r'^lipo -create \\\n.*?^[ \t]*-output "\$BUILD_DIR/libnova_embed_ffi\.a"$',
    f'cp "$BUILD_DIR/libnova_embed_ffi-{rust_target}.a" "$BUILD_DIR/libnova_embed_ffi.a"',
    nova,
)

personality = Path("submodules/nova/safe/embed/check-personality.sh")
text = personality.read_text()
text, count = re.subn(
    r'^for pair in "arm64 aarch64-apple-darwin 11\.0" "x86_64 x86_64-apple-darwin 10\.13"; do$',
    f'for pair in "{arch} {rust_target} 12.0"; do',
    text,
    count=1,
    flags=re.MULTILINE,
)
if count != 1:
    raise SystemExit("expected Nova personality architecture loop")
personality.write_text(text)

tinyasr = "core-xprojects/tinyasr/build.sh"
text = Path(tinyasr).read_text()
text, count = re.subn(
    r'(?m)^for RUST_TARGET in aarch64-apple-darwin x86_64-apple-darwin; do$',
    f'for RUST_TARGET in {rust_target}; do',
    text,
    count=1,
)
if count != 1:
    raise SystemExit("expected TinyASR architecture loop")
replace_lipo(
    text,
    r'^lipo -create \\\n.*?^[ \t]*-output "\$MERGED_LIBRARY"$',
    f'cp "$BUILD_DIR/lib/{rust_target}/release/libtinyasr.a" "$MERGED_LIBRARY"',
    tinyasr,
)

litehtml = "third-party/twidget/litehtml/html5/build-xcframework.sh"
text = host_builds(litehtml)
text = text.replace("libtool -static", "xcrun libtool -static")
Path(litehtml).write_text(text)
replace_lipo(
    text,
    r'^lipo -create .*?\\\n[ \t]*-output "\$BUILD_DIR/liblh_html5\.a"$',
    f'cp "$BUILD_DIR/liblh_html5-{rust_target}.a" "$BUILD_DIR/liblh_html5.a"',
    litehtml,
)
