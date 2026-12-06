"""Derive the custom Term build plan from upstream Ioskeley Mono's plans.

Prints the plan as JSON under buildPlans.<plan name>; the caller converts it to
TOML for nixpkgs' iosevka.
"""

import argparse
import json
import sys
import tomllib
from pathlib import Path

# Keys taken from upstream's IoskeleyMonoTerm plan instead of IoskeleyMono.
TERM_KEYS = ("spacing", "serifs", "noCvSs", "exportGlyphNames", "metricOverride")

# ---------------------------------------------------------------------------
# Reference-font tuning.
#
# Reference metrics, measured from the font and its datasheet, in units
# (upm 1000): advance 600, x-height 518, cap 680, b/d/h/k/l 728,
# typo line 1201, brackets and parens 882 tall, hyphen/equal/plus centre 307.
#
# Every value below was chosen by compiling the candidate, rasterising it at
# the same em size on the same baseline as the reference and scoring pixel IoU
# against it, then confirming by eye. Mean distance over printable ASCII:
# 0.329 -> 0.296 against v2.000, 0.323 -> 0.291 against v2.004.
#
# Provenance: the reference outlines come from a privately licensed copy used
# for measurement only. Nothing is copied from it - no outlines, metrics or
# font data - and no reserved name is used. Every value below selects an
# existing Iosevka variant or metric.
# ---------------------------------------------------------------------------

DESIGN_VARIANTS = {
    # Measured better and confirmed by eye:
    #   paren normal       ( ) 0.90 -> 0.56   round contour, not flat-arc
    #   brace straight     { } 0.64 -> 0.43
    #   caret low          ^   0.87 -> 0.44   position only, see the size note
    #   capital-d more-rounded-serifless  D 0.21 -> 0.15
    # Kept from this package's own choices; upstream Ioskeley Mono has no
    # crossbar on 7 and a fourfold @:
    #   seven straight-serifless-crossbar  (v2.000 has the strikethrough, only
    #                                      v2.004 dropped it)
    #   at threefold
    "paren": "normal",
    "brace": "straight",
    "caret": "low",
    "capital-d": "more-rounded-serifless",
    "seven": "straight-serifless-crossbar",
    "at": "threefold",
}

METRIC_OVERRIDES = {
    # Measured better and confirmed by eye.
    "cap": 680,  # was 690; reference cap height is 680
    "leading": 1200,  # was 1250; reference typo line is 1201
    "symbolMid": 307,  # was Iosevka's 340; reference puts - = + at 307
    "parenSize": 850,  # was 860; puts parens at the reference 882-unit height
    # Caret, grave and tilde are all too large (486x375, 277x358, 506x322
    # against the reference's 359x257, 185x142, 441x187). accentWidth is the
    # only lever that shrinks them: 280 takes the caret to 269 tall and the
    # grave to 257, the best combined score of 182 / 280 / 320 / 400. It also
    # widens diacritics on accented letters; that cost was reviewed and
    # accepted.
    "accentWidth": 280,  # was 182
}

# ---------------------------------------------------------------------------
# Sizes that cannot be tuned. Tested and reverted:
#
# * Bracket, paren and brace width is baked into the glyphs: the reference
#   paren is 258 units wide, Iosevka's narrowest is 317. parenSize moves height
#   only, and lowering it wrecks the brackets and slashes (parenSize 600 takes
#   [ ] to 0.93 and / to 0.64, mean 0.296 -> 0.326). The reference also pulls
#   ( 45 units right and ) 45 units left; no key translates a glyph sideways.
# * The caret and grave arms are the sidebearing span, so the only way to
#   shorten them is sb, which shrinks every letter with them: at sb 110 the
#   caret arms go 478 -> 428 but H goes 430 -> 380 against the reference's 444
#   and the mean over ASCII 0.296 -> 0.381. Rejected; sb stays at 85 and the
#   arms stay wider than the reference's.
# * The asterisk is 484x458 against the reference's 425x404; only its position
#   is a knob, not its size.
# ---------------------------------------------------------------------------


def custom_plan(plans, family):
    plan = plans["IoskeleyMono"]
    term = plans["IoskeleyMonoTerm"]
    for key in TERM_KEYS:
        plan[key] = term[key]
    plan["family"] = family
    plan["widths"] = {"Normal": plan["widths"]["Normal"]}
    plan["variants"]["design"].update(DESIGN_VARIANTS)
    plan["metricOverride"].update(METRIC_OVERRIDES)
    return plan


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("upstream_plan", type=Path)
    parser.add_argument("--plan-name", required=True)
    parser.add_argument("--family", required=True)
    args = parser.parse_args()
    plans = tomllib.loads(args.upstream_plan.read_text())["buildPlans"]
    plan = custom_plan(plans, args.family)
    json.dump({"buildPlans": {args.plan_name: plan}}, sys.stdout)


if __name__ == "__main__":
    main()
