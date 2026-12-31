"""Check upstream-tracked nixpkgs packages and conditional override behaviour.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import json
from pathlib import Path
from typing import TypedDict

from tests.process import run

ROOT = Path(__file__).resolve().parents[1]
NIX_EVAL = ROOT / "tests/nix/eval.nix"


class UpstreamEvaluation(TypedDict):
    """Evaluated status of a single upstream-tracked nixpkgs package."""

    attribute: str
    hasOverride: bool
    baseVersion: str
    pinnedVersion: str
    overlaidVersion: str
    nurVersion: str
    baseIsOlder: bool
    overlaidAtLeastPinned: bool
    nurAtLeastPinned: bool
    derivationsMatch: bool
    hasAttila: bool


def upstream_errors(results: dict[str, list[UpstreamEvaluation]]) -> list[str]:
    """Report version, maintainer, or stale-override issues for tracked nixpkgs packages.

    Returns:
        Descriptions of any upstream-tracking mismatches across supported systems.
    """
    errors: list[str] = []
    for system, entries in sorted(results.items()):
        for entry in entries:
            attr = entry["attribute"]
            pinned = entry["pinnedVersion"]
            if not entry["hasAttila"]:
                errors.append(f"{system} {attr}: missing lib.maintainers.attila")
            if not entry["overlaidAtLeastPinned"]:
                errors.append(
                    f"{system} {attr}: overlaid version {entry['overlaidVersion']} is older than pinned {pinned}",
                )
            if not entry["nurAtLeastPinned"]:
                errors.append(f"{system} {attr}: NUR version {entry['nurVersion']} is older than pinned {pinned}")
            if not entry["derivationsMatch"]:
                errors.append(f"{system} {attr}: overlay derivation differs from default.nix")
            if entry["hasOverride"] and not entry["baseIsOlder"]:
                errors.append(
                    f"{system} {attr}: override is redundant because nixpkgs already has {entry['baseVersion']}"
                    f" (>= {pinned})",
                )
    return errors


def test_upstream_packages_match_pinned_versions(nix: str) -> None:
    """Every upstream-tracked package evaluates to at least its nvfetcher-pinned version."""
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
        "upstreamPackages",
        "--argstr",
        "root",
        str(ROOT),
        separate_stderr=True,
    )
    errors = upstream_errors(json.loads(result.output))
    assert not errors, "\n".join(errors)


def test_conditional_upstream_override_behaviour(tmp_path: Path, nix: str) -> None:
    """Overrides apply only when upstream is older and passthroughs leave the overlay untouched."""
    top_override = tmp_path / "pkgs/by-name/to/top-pkg/package.nix"
    top_override.parent.mkdir(parents=True)
    top_override.write_text(
        """{lib, top-pkg, source}:
top-pkg.overrideAttrs (_finalAttrs: prevAttrs: {
  version = lib.removePrefix "v" source.version;
  passthru = (prevAttrs.passthru or {}) // {upgraded = true;};
})
""",
        encoding="utf-8",
    )
    py_override = tmp_path / "pkgs/by-name/py/py-pkg/package.nix"
    py_override.parent.mkdir(parents=True)
    py_override.write_text(
        """{lib, py-pkg, source}:
py-pkg.overrideAttrs (_finalAttrs: prevAttrs: {
  version = lib.removePrefix "v" source.version;
  passthru = (prevAttrs.passthru or {}) // {upgraded = true;};
})
""",
        encoding="utf-8",
    )
    (tmp_path / "sources.nix").write_text(
        """{}: {
  top-pkg = {version = "v2.0.0"; src = null;};
  passthrough-pkg = {version = "v1.0.0"; src = null;};
  py-pkg = {version = "v2.0.0"; src = null;};
  py-passthrough = {version = "v1.0.0"; src = null;};
}
""",
        encoding="utf-8",
    )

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
        "upstreamOverrideBehaviour",
        "--argstr",
        "root",
        str(ROOT),
        "--argstr",
        "fixtureRoot",
        str(tmp_path),
        separate_stderr=True,
    )
    payload = json.loads(result.output)

    older = payload["older"]
    assert older["overlayHasTop"] is True
    assert older["overlayHasPassthrough"] is False
    assert older["overlaidTopVersion"] == "2.0.0"
    assert older["overlaidTopUpgraded"] is True
    assert older["nurTopVersion"] == "2.0.0"
    assert older["nurTopUpgraded"] is True
    assert older["nurPassthroughMatchesBase"] is True
    assert older["overlaidPyVersion"] == "2.0.0"
    assert older["overlaidPyUpgraded"] is True
    assert older["nurPyVersion"] == "2.0.0"
    assert older["nurPyUpgraded"] is True
    assert older["nurPyPassthroughMatchesBase"] is True

    equal = payload["equal"]
    assert equal["overlaidTopVersion"] == "2.0.0"
    assert equal["overlaidTopUpgraded"] is False
    assert equal["overlaidTopMatchesBase"] is True
    assert equal["nurTopUpgraded"] is False
    assert equal["overlaidPyVersion"] == "2.0.0"
    assert equal["overlaidPyUpgraded"] is False
    assert equal["overlaidPyMatchesBase"] is True
    assert equal["nurPyUpgraded"] is False

    newer = payload["newer"]
    assert newer["overlaidTopVersion"] == "3.0.0"
    assert newer["overlaidTopUpgraded"] is False
    assert newer["overlaidTopMatchesBase"] is True
    assert newer["nurTopVersion"] == "3.0.0"
    assert newer["nurTopUpgraded"] is False
    assert newer["overlaidPyVersion"] == "3.0.0"
    assert newer["overlaidPyUpgraded"] is False
    assert newer["overlaidPyMatchesBase"] is True
    assert newer["nurPyVersion"] == "3.0.0"
    assert newer["nurPyUpgraded"] is False

    missing = payload["missing"]
    assert missing["overlayHasTop"] is False
    assert missing["overlayHasPassthrough"] is False
    assert missing["nurHasTop"] is False
    assert missing["nurHasPassthrough"] is False
    assert missing["nurHasPy"] is False
    assert missing["nurHasPyPassthrough"] is False


def test_upstream_errors_reporting() -> None:
    """Stale versions, missing maintainers, derivation drift and redundant overrides are reported."""
    results: dict[str, list[UpstreamEvaluation]] = {
        "x86_64-linux": [
            {
                "attribute": "example-pkg",
                "hasOverride": False,
                "baseVersion": "1.0.0",
                "pinnedVersion": "2.0.0",
                "overlaidVersion": "1.0.0",
                "nurVersion": "1.0.0",
                "baseIsOlder": True,
                "overlaidAtLeastPinned": False,
                "nurAtLeastPinned": False,
                "derivationsMatch": True,
                "hasAttila": True,
            },
            {
                "attribute": "python3Packages.example-py",
                "hasOverride": True,
                "baseVersion": "1.2.3",
                "pinnedVersion": "1.2.3",
                "overlaidVersion": "1.2.3",
                "nurVersion": "1.2.3",
                "baseIsOlder": False,
                "overlaidAtLeastPinned": True,
                "nurAtLeastPinned": True,
                "derivationsMatch": False,
                "hasAttila": False,
            },
        ],
    }
    assert upstream_errors(results) == [
        "x86_64-linux example-pkg: overlaid version 1.0.0 is older than pinned 2.0.0",
        "x86_64-linux example-pkg: NUR version 1.0.0 is older than pinned 2.0.0",
        "x86_64-linux python3Packages.example-py: missing lib.maintainers.attila",
        "x86_64-linux python3Packages.example-py: overlay derivation differs from default.nix",
        "x86_64-linux python3Packages.example-py: override is redundant because nixpkgs already has 1.2.3 (>= 1.2.3)",
    ]
