"""Check RFC 140 by-name package layout and its prek guard.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import shutil
from pathlib import Path

from tests.process import run

ROOT = Path(__file__).resolve().parents[1]
BY_NAME_PARTS = 4
SHARD_LENGTH = 2


def layout_errors(packages: Path) -> list[str]:
    """Return RFC 140 path and filename errors for expressions under pkgs/.

    Returns:
        Descriptions of any package expressions that violate the by-name layout.
    """
    files = sorted(packages.rglob("*.nix"))
    if not files:
        return ["No package expressions found under pkgs/"]
    errors: list[str] = []
    for path in files:
        relative = path.relative_to(packages)
        parts = relative.parts
        if len(parts) != BY_NAME_PARTS or parts[0] != "by-name":
            errors.append(f"{relative.as_posix()}: expected pkgs/by-name/<shard>/<name>/package.nix")
            continue
        _, shard, name, filename = parts
        expected_shard = name[:SHARD_LENGTH].lower()
        if len(name) < SHARD_LENGTH or shard != expected_shard:
            errors.append(f"{relative.as_posix()}: expected shard {expected_shard!r}, got {shard!r}")
        if filename != "package.nix":
            errors.append(f"{relative.as_posix()}: expected package.nix, got {filename}")
    return errors


def test_repository_by_name_layout() -> None:
    """Every package expression under pkgs/ conforms to RFC 140."""
    errors = layout_errors(ROOT / "pkgs")
    assert not errors, "\n".join(errors)


def test_layout_error_reporting(tmp_path: Path) -> None:
    """Report packages outside by-name, wrong shards and non-package.nix entry points."""
    packages = tmp_path / "pkgs"
    packages.mkdir()
    assert layout_errors(packages) == ["No package expressions found under pkgs/"]

    valid = packages / "by-name/py/pyobjc-framework-SystemConfiguration/package.nix"
    valid.parent.mkdir(parents=True)
    valid.touch()
    assert not layout_errors(packages)

    flat = packages / "flat/default.nix"
    flat.parent.mkdir(parents=True)
    flat.touch()

    wrong_shard = packages / "by-name/XX/example/package.nix"
    wrong_shard.parent.mkdir(parents=True)
    wrong_shard.touch()

    default_nix = packages / "by-name/ex/example/default.nix"
    default_nix.parent.mkdir(parents=True)
    default_nix.touch()

    assert layout_errors(packages) == [
        "by-name/XX/example/package.nix: expected shard 'ex', got 'XX'",
        "by-name/ex/example/default.nix: expected package.nix, got default.nix",
        "flat/default.nix: expected pkgs/by-name/<shard>/<name>/package.nix",
    ]


def test_prek_rejects_by_name_default_nix(tmp_path: Path, git: str, prek: str) -> None:
    """Prek fails when a default.nix appears under pkgs/by-name/??/*/."""
    shutil.copyfile(ROOT / "prek.toml", tmp_path / "prek.toml")
    run(tmp_path, git, "init")

    default_nix = tmp_path / "pkgs/by-name/ex/example/default.nix"
    default_nix.parent.mkdir(parents=True)
    default_nix.write_text("{}\n", encoding="utf-8")
    run(tmp_path, git, "add", "prek.toml", "pkgs/by-name/ex/example/default.nix")

    failed = run(tmp_path, prek, "run", "no-by-name-default-nix", "--all-files", check=False)
    assert failed.returncode != 0, failed.output
    assert "pkgs/by-name/ex/example/default.nix" in failed.output

    package_nix = default_nix.with_name("package.nix")
    default_nix.rename(package_nix)
    run(tmp_path, git, "add", "-A")

    passed = run(tmp_path, prek, "run", "no-by-name-default-nix", "--all-files")
    assert passed.returncode == 0
