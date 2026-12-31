"""Check evaluated package maintainers across the supported platforms.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import json
from pathlib import Path
from typing import TypedDict

from tests.process import run

ROOT = Path(__file__).resolve().parents[1]


class MaintainerExport(TypedDict):
    """Evaluated metadata for a single exported package attribute."""

    attribute: str
    isDerivation: bool
    hasAttila: bool


def package_names(packages: Path) -> dict[str, str]:
    """Map package files to their exported names, rejecting ambiguous names.

    Returns:
        The export name and relative path of each package expression.
    """
    files = sorted(packages.rglob("*.nix"))
    names: dict[str, str] = {}
    for path in files:
        name = path.parent.name if path.name == "package.nix" else path.stem.replace("_", "-")
        relative = path.relative_to(packages).as_posix()
        assert name not in names, f"{relative}: package name {name} also used by {names.get(name)}"
        names[name] = relative
    assert names, "No package expressions found under pkgs/"
    return names


def maintainer_errors(
    names: dict[str, str],
    results: dict[str, dict[str, list[MaintainerExport]]],
) -> list[str]:
    """Report unexported expressions and evaluated packages missing the maintainer.

    Returns:
        Descriptions of any package metadata or coverage errors.
    """
    errors: list[str] = []
    for name, path in names.items():
        exports = [(system, value) for system, packages in results.items() for value in packages.get(name, [])]
        if not exports:
            errors.append(f"{path}: no exported package found on any supported system")
        for system, export in exports:
            if not export["isDerivation"]:
                errors.append(f"{path}: {system} {export['attribute']} is not a derivation")
            elif not export["hasAttila"]:
                errors.append(f"{path}: {system} {export['attribute']} is missing lib.maintainers.attila")
    return errors


def test_package_maintainers(nix: str) -> None:
    """Every local package export includes Attila in its evaluated maintainers."""
    names = package_names(ROOT / "pkgs")
    # Evaluate both package scopes: Python applications and their modules may
    # differ, and the PyObjC package is only exported on Darwin.
    result = run(
        ROOT,
        nix,
        "eval",
        "--extra-experimental-features",
        "nix-command flakes",
        "--impure",
        "--json",
        "--file",
        str(ROOT / "tests/nix/eval.nix"),
        "packageMaintainers",
        "--argstr",
        "root",
        str(ROOT),
        "--argstr",
        "namesJson",
        json.dumps(list(names)),
        separate_stderr=True,
    )
    errors = maintainer_errors(names, json.loads(result.output))
    assert not errors, "\n".join(errors)


def test_maintainer_errors() -> None:
    """Missing maintainers, exports and non-packages are reported separately."""
    names = {
        "missing": "by-name/mi/missing/package.nix",
        "absent": "by-name/ab/absent/package.nix",
        "invalid": "by-name/in/invalid/package.nix",
    }
    results: dict[str, dict[str, list[MaintainerExport]]] = {
        "x86_64-linux": {
            "missing": [{"attribute": "missing", "isDerivation": True, "hasAttila": False}],
            "invalid": [{"attribute": "invalid", "isDerivation": False, "hasAttila": False}],
        },
    }
    assert maintainer_errors(names, results) == [
        "by-name/mi/missing/package.nix: x86_64-linux missing is missing lib.maintainers.attila",
        "by-name/ab/absent/package.nix: no exported package found on any supported system",
        "by-name/in/invalid/package.nix: x86_64-linux invalid is not a derivation",
    ]
