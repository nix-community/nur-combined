"""Checks the lists of presets and charsets against the source of PSF Nova."""

import argparse
import sys
import tomllib
from pathlib import Path

from scripts.lib import Charset, Glyph

parser = argparse.ArgumentParser()
parser.add_argument("--presets", nargs="+", required=True)
parser.add_argument("--charsets", nargs="+", required=True)
args = parser.parse_args()

flavors = tomllib.loads(Path("flavors.toml").read_text())["flavor"]
presets = {f.get("suffix", f["base_charset"]) for f in flavors}

available = Glyph.map_by_size("1x").keys() & Glyph.map_by_size("2x").keys()
charsets = {
    c.name
    for c in Charset.list_all()
    if all(cp.value in available for cp in c.codepoints())
}

ok = True
for kind, listed, actual in [
    ("presets", set(args.presets), presets),
    ("charsets", set(args.charsets), charsets),
]:
    if listed != actual:
        ok = False
        print(f"{kind} to add: {sorted(actual - listed)}", file=sys.stderr)
        print(f"{kind} to remove: {sorted(listed - actual)}", file=sys.stderr)
sys.exit(not ok)
