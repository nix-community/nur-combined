"""Stretch the meter squares so adjacent ones join into a continuous bar.

U+25A0, U+25A1 and U+25E7 are scaled horizontally to span their whole advance
width. Composite glyphs that reuse those outlines, such as the ballot box, are
pointed at preserved copies so they keep their original shape.

`--check` verifies a converted tree against its source.
"""

import argparse
import shutil
from copy import deepcopy
from pathlib import Path

from fontTools.ttLib import TTFont  # type: ignore[import-not-found]  # ty: ignore[import-not-found]
from fontTools.ttLib.tables.ttProgram import Program  # type: ignore[import-not-found]  # ty: ignore[import-not-found]

CODEPOINTS = (0x25A0, 0x25A1, 0x25E7)  # ■ □ ◧
PRESERVED_SUFFIX = ".meter-original"
CHANGED_TABLES = {"GlyphOrder", "glyf", "loca", "hmtx", "hhea", "head", "maxp", "post"}
# The post table gains glyph names; its fixed 32-byte header must not change.
POST_HEADER_SIZE = 32


def meter_glyphs(font):
    cmap = font.getBestCmap()
    return {cmap[codepoint] for codepoint in CODEPOINTS}


def shared_outlines(font):
    """Map each meter glyph used as a component to the name of its preserved copy."""
    meters = meter_glyphs(font)
    glyf = font["glyf"]
    return {
        component.glyphName: component.glyphName + PRESERVED_SUFFIX
        for name in font.getGlyphOrder()
        if glyf[name].isComposite()
        for component in glyf[name].components
        if component.glyphName in meters
    }


def rename_components(glyph, renames):
    if glyph.isComposite():
        for component in glyph.components:
            component.glyphName = renames.get(component.glyphName, component.glyphName)


def stretched_coordinates(glyph, advance):
    """Scale x so the outline's bounds run from 0 to the advance width."""
    left, right = glyph.xMin, glyph.xMax
    return [
        (round((x - left) * advance / (right - left)), y) for x, y in glyph.coordinates
    ]


def connect(font):
    glyf, hmtx = font["glyf"], font["hmtx"]
    preserved = shared_outlines(font)
    for name, copy in preserved.items():
        glyf[copy] = deepcopy(glyf[name])
        hmtx[copy] = hmtx[name]
    for name in font.getGlyphOrder():
        rename_components(glyf[name], preserved)
    for name in meter_glyphs(font):
        connect_glyph(font, name)


def connect_glyph(font, name):
    glyph = font["glyf"][name]
    if glyph.isComposite():
        raise ValueError(f"{name}: expected a simple meter-square outline")
    glyph.recalcBounds(font["glyf"])
    advance, _ = font["hmtx"][name]
    if glyph.xMax <= glyph.xMin or advance <= 0:
        raise ValueError(f"{name}: invalid meter-square dimensions")
    glyph.coordinates[:] = stretched_coordinates(glyph, advance)
    # Hinting written for the old outline no longer applies.
    glyph.program = Program()
    glyph.program.fromBytecode([])
    glyph.recalcBounds(font["glyf"])
    font["hmtx"][name] = (advance, 0)


def font_paths(root):
    paths = sorted(root.rglob("*.ttf"))
    if not paths:
        raise FileNotFoundError(f"No fonts found under {root}")
    return paths


def convert(source, destination):
    # copyfile drops the read-only mode of store paths so the copies can be rewritten.
    shutil.copytree(
        source, destination, dirs_exist_ok=True, copy_function=shutil.copyfile
    )
    for path in font_paths(destination):
        with TTFont(path, recalcTimestamp=False) as font:
            connect(font)
            font.save(path)


def check_meter_glyph(original, modified, name):
    before = original["glyf"][name]
    after = modified["glyf"][name]
    before.recalcBounds(original["glyf"])
    after.recalcBounds(modified["glyf"])
    advance, _ = original["hmtx"][name]
    assert modified["hmtx"][name] == (advance, 0), name
    assert (after.xMin, after.xMax) == (0, advance), name
    assert (after.yMin, after.yMax) == (before.yMin, before.yMax), name
    assert list(after.coordinates) == stretched_coordinates(before, advance), name
    assert after.endPtsOfContours == before.endPtsOfContours, name
    assert after.flags == before.flags, name
    assert not after.program.getBytecode(), name


def check_font(original, modified):
    assert modified.getBestCmap() == original.getBestCmap()
    preserved = shared_outlines(original)
    assert modified.getGlyphOrder() == original.getGlyphOrder() + list(
        preserved.values()
    )
    original_glyf, modified_glyf = original["glyf"], modified["glyf"]

    for name, copy in preserved.items():
        assert modified["hmtx"][copy] == original["hmtx"][name], name
        assert modified_glyf[copy].compile(modified_glyf) == original_glyf[
            name
        ].compile(original_glyf), name

    meters = meter_glyphs(original)
    for name in meters:
        check_meter_glyph(original, modified, name)

    restored = {copy: name for name, copy in preserved.items()}
    for name in original.getGlyphOrder():
        if name in meters:
            continue
        assert modified["hmtx"][name] == original["hmtx"][name], name
        glyph = deepcopy(modified_glyf[name])
        rename_components(glyph, restored)
        assert glyph.compile(original_glyf) == original_glyf[name].compile(
            original_glyf
        ), name

    assert (
        modified.getTableData("post")[:POST_HEADER_SIZE]
        == original.getTableData("post")[:POST_HEADER_SIZE]
    )
    for tag in original.keys():  # noqa: SIM118
        if tag not in CHANGED_TABLES:
            assert modified.getTableData(tag) == original.getTableData(tag), tag


def check(source, destination):
    paths = font_paths(source)
    assert len(paths) == len(font_paths(destination))
    for path in paths:
        with (
            TTFont(path) as original,
            TTFont(destination / path.relative_to(source)) as modified,
        ):
            try:
                check_font(original, modified)
            except AssertionError as error:
                raise AssertionError(f"{path}: {error}") from error
    print(
        f"Verified {len(paths)} fonts: U+25A0, U+25A1 and U+25E7 span one cell; "
        "vertical bounds, other glyphs and layout tables preserved"
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    if args.check:
        check(args.source, args.destination)
    else:
        convert(args.source, args.destination)
