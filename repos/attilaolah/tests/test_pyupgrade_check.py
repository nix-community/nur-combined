"""Tests for the pyupgrade checking script.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import os
from pathlib import Path

from tests.process import run

ROOT = Path(__file__).resolve().parents[1]


def test_runner_handles_errors_and_cleans_up(tmp_path: Path) -> None:
    """Report original paths, preserve files, and remove temporary copies on errors."""
    source = tmp_path / "-leading space.py"
    source.write_text("value = 1\n", encoding="utf-8")
    temp = tmp_path / "temporary files"
    temp.mkdir()
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    fake = bin_dir / "pyupgrade"
    fake.write_text("#!/bin/sh\nexit 42\n", encoding="utf-8")
    fake.chmod(0o755)
    env = os.environ.copy()
    env["PATH"] = f"{bin_dir}{os.pathsep}{env['PATH']}"
    env["TMPDIR"] = str(temp)

    result = run(
        tmp_path,
        "bash",
        str(ROOT / "scripts/pyupgrade_check.sh"),
        source.name,
        "missing file.py",
        check=False,
        env=env,
    )
    assert result.returncode != 0, result.output
    assert f"pyupgrade failed or would change: {source.name}" in result.output
    assert "Could not copy: missing file.py" in result.output
    assert source.read_text(encoding="utf-8") == "value = 1\n"
    assert not list(temp.iterdir())
