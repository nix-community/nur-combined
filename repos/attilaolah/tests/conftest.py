"""Shared pytest fixtures for repository tests.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import shutil

import pytest


def _require_executable(name: str) -> str:
    """Return the resolved path to a required executable on PATH.

    Returns:
        Absolute path to the executable.
    """
    path = shutil.which(name)
    if path is None:
        pytest.fail(f"{name} is required to run this test")
    return path


@pytest.fixture(scope="session")
def git() -> str:
    """Return the path to the git executable.

    Returns:
        Absolute path to git.
    """
    return _require_executable("git")


@pytest.fixture(scope="session")
def nix() -> str:
    """Return the path to the nix executable.

    Returns:
        Absolute path to nix.
    """
    return _require_executable("nix")


@pytest.fixture(scope="session")
def prek() -> str:
    """Return the path to the prek executable.

    Returns:
        Absolute path to prek.
    """
    return _require_executable("prek")


@pytest.fixture(scope="session")
def pyright() -> str:
    """Return the path to the pyright executable.

    Returns:
        Absolute path to pyright.
    """
    return _require_executable("pyright")


@pytest.fixture(scope="session")
def ruff() -> str:
    """Return the path to the ruff executable.

    Returns:
        Absolute path to ruff.
    """
    return _require_executable("ruff")


@pytest.fixture(scope="session")
def ty() -> str:
    """Return the path to the ty executable.

    Returns:
        Absolute path to ty.
    """
    return _require_executable("ty")
