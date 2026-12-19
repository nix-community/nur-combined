"""Low-interaction IIS honeypot.

The implementation lives in iis-honeypot.py at the repository root, shared
by every packaging format. This package loads that file so PyPI, distro
packages, Snap, and Homebrew all run identical code.
"""
import importlib.util
import os
import pathlib
import sys

_here = pathlib.Path(__file__).resolve().parent
_candidates = [
    _here / "iis-honeypot.py",
    _here.parent / "iis-honeypot.py",
]
_script = next((p for p in _candidates if p.is_file()), _candidates[0])

sys.path.insert(0, str(_script.parent))
_spec = importlib.util.spec_from_file_location("iis_honeypot_impl", _script)
_impl = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_impl)


def main():
    # iisstart.png is looked up relative to the working directory or
    # /usr/local/bin. Run from the package directory so the bundled
    # image is found when installed from PyPI.
    try:
        os.chdir(_here)
    except OSError:
        pass
    return _impl.main()


__all__ = ["main"]
