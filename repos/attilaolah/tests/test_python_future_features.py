"""Detect Python 3.16 toolchain support that warrants updating the source.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

from pathlib import Path

from tests.process import run


def _all_accept(tmp_path: Path, code: str, *commands: tuple[str, ...]) -> bool:
    """Return whether every checker accepts a minimal probe snippet."""
    probe = tmp_path / "probe.py"
    probe.write_text(code, encoding="utf-8")
    return all(run(tmp_path, *command, str(probe), check=False).returncode == 0 for command in commands)


def test_sys_exit_constants_are_unsupported_by_checkers(tmp_path: Path, pyright: str, ty: str) -> None:
    """Prompt a source upgrade once pyright and ty support sys.EXIT_SUCCESS/EXIT_FAILURE."""
    supported = _all_accept(
        tmp_path,
        "import sys\n_ = (sys.EXIT_SUCCESS, sys.EXIT_FAILURE)\n",
        (pyright,),
        (ty, "check", "--python-version", "3.16"),
    )
    assert not supported, (
        "pyright and ty now support sys.EXIT_SUCCESS/EXIT_FAILURE: update the source and remove this test"
    )


def test_none_coalescing_is_unsupported_by_checkers(tmp_path: Path, pyright: str, ruff: str, ty: str) -> None:
    """Prompt a source review once ruff, pyright and ty support None-coalescing syntax."""
    supported = _all_accept(
        tmp_path,
        "_ = None ?? 1\n",
        (ruff, "check", "--isolated", "--select", "E9"),
        (pyright,),
        (ty, "check", "--python-version", "3.16"),
    )
    assert not supported, "ruff, pyright and ty now support ??: review the source and remove this test"
