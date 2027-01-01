"""Check repository package inventory against nvfetcher source inventories.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import json
import tomllib
from pathlib import Path
from typing import TypeIs

import pytest

ROOT = Path(__file__).resolve().parents[1]
EXCEPTIONS: dict[str, str] = {}


def _is_object_dict(value: object) -> TypeIs[dict[object, object]]:
    return isinstance(value, dict)


def _is_str_dict(value: object) -> TypeIs[dict[str, object]]:
    return _is_object_dict(value) and all(isinstance(key, str) for key in value)


def _is_object_list(value: object) -> TypeIs[list[object]]:
    return isinstance(value, list)


def _is_nonempty_str_list(value: object) -> TypeIs[list[str]]:
    return _is_object_list(value) and bool(value) and all(isinstance(item, str) and item for item in value)


def inventory_errors(config: dict[str, object], generated: dict[str, object]) -> list[str]:
    """Return errors in configured and generated source keys and entry shape."""
    errors: list[str] = []
    configured = set(config)
    recorded = set(generated)
    errors.extend(f"{name}: missing from generated JSON" for name in sorted(configured - recorded))
    errors.extend(f"{name}: missing from nvfetcher configuration" for name in sorted(recorded - configured))
    for name in sorted(configured):
        entry = config[name]
        if not _is_str_dict(entry) or not entry.get("src") or not entry.get("fetch"):
            errors.append(f"{name}: configuration requires src and fetch")
    for name in sorted(recorded):
        entry = generated[name]
        if not _is_str_dict(entry) or entry.get("name") != name or not entry.get("version") or not entry.get("src"):
            errors.append(f"{name}: invalid generated JSON entry")

    return errors


def source_mappings(packages: Path, package_files: dict[str, Path], errors: list[str]) -> dict[str, list[str]]:
    """Return optional local filename-to-source mappings, recording errors."""
    mappings: dict[str, list[str]] = {}
    for mapping_file in packages.rglob("nvfetcher_sources.toml"):
        mapping = tomllib.loads(mapping_file.read_text(encoding="utf-8"))
        for filename, sources in mapping.get("packages", {}).items():
            if Path(filename).name != filename:
                errors.append(f"{mapping_file.relative_to(packages)}: mapping must use local filenames: {filename}")
                continue
            path = (mapping_file.parent / filename).relative_to(packages).as_posix()
            if path not in package_files:
                errors.append(f"{path}: mapping does not name a package file")
            if _is_nonempty_str_list(sources):
                mappings[path] = sources
            else:
                errors.append(f"{path}: mapping must be a non-empty list of source names")
    return mappings


def coverage_errors(root: Path) -> list[str]:
    """Return inventory errors without claiming to evaluate Nix source usage."""
    packages = root / "pkgs"
    config = tomllib.loads((root / "nvfetcher.toml").read_text(encoding="utf-8"))
    generated = json.loads((root / "_sources/generated.json").read_text(encoding="utf-8"))
    errors = inventory_errors(config, generated)
    if not (root / "_sources/generated.nix").is_file():
        errors.append("missing _sources/generated.nix")
    package_files = {path.relative_to(packages).as_posix(): path for path in packages.rglob("*.nix")}
    errors.extend(f"{path}: stale package exception" for path in sorted(EXCEPTIONS.keys() - package_files.keys()))
    mappings = source_mappings(packages, package_files, errors)
    for path, package_file in sorted(package_files.items()):
        if path in EXCEPTIONS:
            if path in mappings:
                errors.append(f"{path}: exception must not have a source mapping")
            continue
        name = package_file.parent.name if package_file.name == "package.nix" else package_file.stem.replace("_", "-")
        for source in mappings.get(path, [name]):
            if source not in config:
                errors.append(f"{path}: missing nvfetcher configuration for {source}")
            if source not in generated:
                errors.append(f"{path}: missing generated JSON source for {source}")
    return errors


def test_repository_source_coverage() -> None:
    """Every package file is covered by the declared source inventory or an exception."""
    errors = coverage_errors(ROOT)
    assert not errors, "\n".join(errors)


def test_coverage_failures_and_local_mappings(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    """Report missing packages, mismatched inventories and invalid exceptions."""
    packages = tmp_path / "pkgs"
    packages.mkdir()
    (tmp_path / "_sources").mkdir()
    (tmp_path / "_sources/generated.nix").touch()
    (tmp_path / "nvfetcher.toml").write_text('[shared]\nsrc.manual = "1"\nfetch.url = "url"\n', encoding="utf-8")
    (tmp_path / "_sources/generated.json").write_text(
        json.dumps({"shared": {"name": "shared", "version": "1", "src": {"type": "url"}}}),
        encoding="utf-8",
    )
    exception = packages / "by-name/py/pyobjc-framework-SystemConfiguration/package.nix"
    monkeypatch.setitem(EXCEPTIONS, "by-name/py/pyobjc-framework-SystemConfiguration/package.nix", "test exception")
    exception.parent.mkdir(parents=True)
    exception.touch()
    by_name = packages / "by-name/sh/shared/package.nix"
    by_name.parent.mkdir(parents=True)
    by_name.touch()
    group = packages / "group"
    group.mkdir()
    (group / "first.nix").touch()
    (group / "second.nix").touch()
    errors = coverage_errors(tmp_path)
    assert "group/first.nix: missing nvfetcher configuration for first" in errors
    assert "group/second.nix: missing generated JSON source for second" in errors
    (group / "nvfetcher_sources.toml").write_text(
        '[packages]\n"first.nix" = ["shared"]\n"second.nix" = ["shared"]\n',
        encoding="utf-8",
    )
    assert not coverage_errors(tmp_path)

    (tmp_path / "_sources/generated.json").write_text('{"other": {}}', encoding="utf-8")
    errors = coverage_errors(tmp_path)
    assert "shared: missing from generated JSON" in errors
    assert "other: missing from nvfetcher configuration" in errors
    assert "other: invalid generated JSON entry" in errors
    assert "group/first.nix: missing generated JSON source for shared" in errors
    (tmp_path / "nvfetcher.toml").write_text("[shared]\n", encoding="utf-8")
    assert "shared: configuration requires src and fetch" in coverage_errors(tmp_path)
    (tmp_path / "_sources/generated.nix").unlink()
    exception.unlink()
    errors = coverage_errors(tmp_path)
    assert "missing _sources/generated.nix" in errors
    assert "by-name/py/pyobjc-framework-SystemConfiguration/package.nix: stale package exception" in errors
    (group / "nvfetcher_sources.toml").write_text('[packages]\n"missing.nix" = []\n', encoding="utf-8")
    errors = coverage_errors(tmp_path)
    assert "group/missing.nix: mapping does not name a package file" in errors
    assert "group/missing.nix: mapping must be a non-empty list of source names" in errors
    (group / "nvfetcher_sources.toml").write_text('[packages]\n"../first.nix" = ["shared"]\n', encoding="utf-8")
    assert "group/nvfetcher_sources.toml: mapping must use local filenames: ../first.nix" in coverage_errors(tmp_path)
