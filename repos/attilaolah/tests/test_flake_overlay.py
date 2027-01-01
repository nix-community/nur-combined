"""Check that the flake exposes overlays.default rather than top-level packages.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import json
from pathlib import Path

from tests.process import run

ROOT = Path(__file__).resolve().parents[1]
NIX_EVAL = ROOT / "tests/nix/eval.nix"


def test_flake_overlay_matches_nur_exports(nix: str) -> None:
    """Flake exports overlays.default without packages, matching default.nix derivations."""
    result = run(
        ROOT,
        nix,
        "eval",
        "--extra-experimental-features",
        "nix-command flakes",
        "--impure",
        "--json",
        "--file",
        str(NIX_EVAL),
        "flakeOverlay",
        "--argstr",
        "root",
        str(ROOT),
        separate_stderr=True,
    )
    payload = json.loads(result.output)
    assert all(not exported for exported in payload["packagesBySystem"].values()), payload["packagesBySystem"]
    assert payload["systems"]
    for system, checks in payload["systems"].items():
        assert checks["topLevelMatch"], f"{system}: overlaid top-level derivations differ from default.nix"
        assert checks["pythonModulesMatch"], f"{system}: overlaid python3Packages derivations differ from default.nix"
        assert checks["preservesPytest"], f"{system}: overlay clobbered nixpkgs python3Packages"
        assert checks["extendsPython316"], f"{system}: overlay did not extend python316Packages"


def test_nur_no_pkgs_exposes_default_overlay(nix: str) -> None:
    """Importing default.nix with pkgs = null exposes overlays.default for nurNoPkgs."""
    result = run(
        ROOT,
        nix,
        "eval",
        "--extra-experimental-features",
        "nix-command flakes",
        "--impure",
        "--json",
        "--file",
        str(NIX_EVAL),
        "nurNoPkgsOverlay",
        "--argstr",
        "root",
        str(ROOT),
        separate_stderr=True,
    )
    payload = json.loads(result.output)
    assert payload["onlyOverlays"] is True
    assert payload["matchesFlakeOverlay"] is True


def test_unpatched_nur_and_platform_exports(nix: str) -> None:
    """Missing packages and throwing aliases are omitted without changing the overlay."""

    def evaluate(attribute: str) -> dict[str, dict[str, bool]]:
        result = run(
            ROOT,
            nix,
            "eval",
            "--extra-experimental-features",
            "nix-command flakes",
            "--impure",
            "--json",
            "--file",
            str(NIX_EVAL),
            attribute,
            "--argstr",
            "root",
            str(ROOT),
            separate_stderr=True,
        )
        return json.loads(result.output)

    for system, checks in evaluate("unpatchedNUR").items():
        assert all(checks.values()), f"{system}: {checks}"

    patched = evaluate("patchedDarwinExport")
    assert patched["aarch64-darwin"] == {"exported": True, "matchesBase": True}
    assert patched["x86_64-linux"] == {"exported": False, "matchesBase": True}
