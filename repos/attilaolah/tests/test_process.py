"""Tests for the shared process helper.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import sys
from pathlib import Path

import pytest

from tests.process import Result, SeparateResult, run


def test_combined_output(tmp_path: Path) -> None:
    """Existing callers receive both streams in the two-element result."""
    result = run(tmp_path, sys.executable, "-c", "import sys; print('out'); print('err', file=sys.stderr)")
    assert isinstance(result, Result)
    assert result.returncode == 0
    assert set(result.output.splitlines()) == {"out", "err"}
    returncode, output = result
    assert returncode == result.returncode
    assert output == result.output


def test_separate_output(tmp_path: Path) -> None:
    """Capture standard output and error separately, even with large output."""
    result = run(
        tmp_path,
        sys.executable,
        "-c",
        "import sys; sys.stderr.write('e' * 200000); print('out')",
        separate_stderr=True,
    )
    assert isinstance(result, SeparateResult)
    assert result.returncode == 0
    assert result.output == "out\n"
    assert result.stderr == "e" * 200000


def test_separate_failure(tmp_path: Path) -> None:
    """Unchecked failures retain both streams and checked failures report them."""
    status = 7
    args = (sys.executable, "-c", f"import sys; print('out'); print('err', file=sys.stderr); sys.exit({status})")
    result = run(tmp_path, *args, separate_stderr=True, check=False)
    assert isinstance(result, SeparateResult)
    assert result.returncode == status
    assert result.output == "out\n"
    assert result.stderr == "err\n"
    with pytest.raises(AssertionError, match="status 7") as exc_info:
        run(tmp_path, *args, separate_stderr=True)
    assert "out" in str(exc_info.value)
    assert "err" in str(exc_info.value)
