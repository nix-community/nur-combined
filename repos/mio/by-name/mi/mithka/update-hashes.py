#!/usr/bin/env python3
"""Write the TDLib and mithka-tdjson source hashes into package.nix."""

import re
import sys


def main() -> None:
    if len(sys.argv) != 4:
        raise SystemExit(f"usage: {sys.argv[0]} PACKAGE_NIX TDLIB_HASH PATCHES_HASH")

    path, tdlib_hash, patches_hash = sys.argv[1:4]
    text = open(path).read()
    for name, value in (("tdlibHash", tdlib_hash), ("patchesHash", patches_hash)):
        text, count = re.subn(
            r'^(\s*' + name + r' = ")sha256-[^"]*(";)$',
            lambda match: match.group(1) + value + match.group(2),
            text,
            flags=re.MULTILINE,
        )
        if count != 1:
            raise SystemExit(f"expected one {name} line in {path}, found {count}")
    open(path, "w").write(text)


if __name__ == "__main__":
    main()
