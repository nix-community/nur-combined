"""Apply the source patch's asset and default preference to a release APK."""

import argparse
import copy
import io
import re
import shutil
from pathlib import Path
from zipfile import ZipFile


ASSET = "assets/lowMediumErrorPages.js"
OMNI = "assets/omni.ja"
SIGNATURE = re.compile(r"META-INF/(MANIFEST\.MF|[^/]+\.(SF|RSA|DSA|EC))$", re.I)


def copy_entries(source, target, replacements, excluded=()):
    for entry in source.infolist():
        if entry.filename in excluded:
            continue
        new_entry = copy.copy(entry)
        if entry.filename in replacements:
            target.writestr(new_entry, replacements[entry.filename])
        else:
            with source.open(entry) as data, target.open(new_entry, "w") as output:
                shutil.copyfileobj(data, output)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("script", type=Path)
    parser.add_argument("prefs", type=Path)
    parser.add_argument("abi")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()

    # Gecko loads ABI-specific defaults from this path in its packaged omni.ja.
    prefs_path = f"defaults/pref/{args.abi}/geckoview-prefs.js"
    rewritten_omni = io.BytesIO()
    with ZipFile(args.source) as apk:
        apk.getinfo(ASSET)
        with ZipFile(io.BytesIO(apk.read(OMNI))) as omni:
            prefs = omni.read(prefs_path) + b"\n" + args.prefs.read_bytes()
            with ZipFile(rewritten_omni, "w") as rewritten:
                copy_entries(omni, rewritten, {prefs_path: prefs})
        signatures = {
            name for name in apk.namelist() if SIGNATURE.fullmatch(name)
        }
        with ZipFile(args.output, "w") as output:
            copy_entries(
                apk,
                output,
                {ASSET: args.script.read_bytes(), OMNI: rewritten_omni.getvalue()},
                signatures,
            )


if __name__ == "__main__":
    main()
