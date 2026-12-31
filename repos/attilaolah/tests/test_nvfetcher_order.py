"""Check that entries in nvfetcher.toml are sorted alphabetically.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def nvfetcher_entry_names(config_path: Path) -> list[str]:
    """Return top-level entry names in the order they appear in an nvfetcher config.

    Returns:
        Top-level table names parsed from the TOML file in declaration order.
    """
    return list(tomllib.loads(config_path.read_text(encoding="utf-8")))


def unsorted_entry_names(entries: list[str]) -> list[str]:
    """Return entries whose position differs from alphabetical order.

    Returns:
        Entries placed differently from their sorted position, or an empty list.
    """
    return [actual for actual, expected in zip(entries, sorted(entries), strict=True) if actual != expected]


def test_nvfetcher_entries_are_sorted() -> None:
    """Entries in nvfetcher.toml are listed in alphabetical order."""
    entries = nvfetcher_entry_names(ROOT / "nvfetcher.toml")
    out_of_order = unsorted_entry_names(entries)
    assert not out_of_order, f"nvfetcher.toml entries must be sorted alphabetically: {', '.join(out_of_order)}"


def test_nvfetcher_entry_order_detection(tmp_path: Path) -> None:
    """Report unsorted nvfetcher.toml entries and accept sorted ones."""
    config = tmp_path / "nvfetcher.toml"
    config.write_text('[zebra]\nsrc.manual = "1"\n\n[alpha]\nsrc.manual = "1"\n', encoding="utf-8")
    unsorted = nvfetcher_entry_names(config)
    assert unsorted == ["zebra", "alpha"]
    assert unsorted_entry_names(unsorted) == ["zebra", "alpha"]

    config.write_text('[alpha]\nsrc.manual = "1"\n\n[zebra]\nsrc.manual = "1"\n', encoding="utf-8")
    ordered = nvfetcher_entry_names(config)
    assert ordered == ["alpha", "zebra"]
    assert not unsorted_entry_names(ordered)
