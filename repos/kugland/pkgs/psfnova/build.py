"""Runs PSF Nova's build script for a preset, plus charsets and characters.

PYTHONPATH has to contain the source of PSF Nova.
"""

import argparse
import re
import sys
import tomllib
from pathlib import Path

from scripts import build_font

SOURCE = Path(build_font.__file__).parent.parent
SIZES = {"8x16": "1x", "16x32": "2x"}


def codepoints(text: str) -> list[str]:
    """Hex codepoints of "U+2713", or of each character of any other text."""
    if m := re.fullmatch(r"[Uu]\+([0-9A-Fa-f]{4,6})", text):
        return [m[1]]
    return [f"{ord(c):04X}" for c in text]


parser = argparse.ArgumentParser()
parser.add_argument("--preset", required=True)
parser.add_argument("--size", required=True, choices=SIZES)
parser.add_argument("--output", required=True)
parser.add_argument("--charsets", nargs="*", default=[])
parser.add_argument("--character", dest="characters", action="append", default=[])
args = parser.parse_args()

flavors = tomllib.loads((SOURCE / "flavors.toml").read_text())["flavor"]
flavor = {f.get("suffix", f["base_charset"]): f for f in flavors}[args.preset]

argv = ["-s", SIZES[args.size], "-o", args.output, "-b", flavor["base_charset"]]
for charset in flavor.get("additional_charsets", []) + args.charsets:
    argv += ["-a", charset]

for glyph in flavor.get("additional_glyphs", []):
    argv += ["-g", glyph]
for text in args.characters:
    for codepoint in codepoints(text):
        argv += ["-g", codepoint]

sys.argv = ["build_font", *argv]
try:
    build_font.main()
except ValueError as e:
    # No glyph for a character, or more than 512 glyphs.
    sys.exit(f"psfnova: {e}")
