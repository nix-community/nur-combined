#!/usr/bin/env python3
import ctypes
import os
import sys


FORWARDS = {
    "4O7+bRkRUe8": 41,
    "Fc8qxlKINYQ": 42,
    "HJ1n138CQ2g": 43,
    "PwsHbErG+e8": 44,
    "QWSxBzf6lAg": 45,
    "TL86glUrmUw": 46,
    "iNjkt9Poblw": 47,
    "jltWpVKtetg": 48,
    "po1X86mgHDU": 49,
    "tuscfitnhEo": 50,
    "zXvd6iNyfgc": 51,
}

STUBS = (
    "+MCXJlWdi+s",
    "7QLrixwVHcU",
    "9r7dM3puxMk",
    "AhqlQ8cngrk",
    "DicBhsm2iR4",
    "Fz+01Q4GjpM",
    "HFM-KkVMVps",
    "KXBnxqAeTuo",
    "O7dIZQrwVFY",
    "OTilStjd9L8",
    "YpkGsMXP3ew",
    "co2NCj--pnc",
    "hvoLYhc4cq0",
    "n1fn2KFeLDA",
    "r8mVMwlafF8",
    "rjU70FGcXDw",
    "wapB9dMovnk",
    "yn2loAZJRfk",
    "zl35YNs9jnI",
    "zw+celG7zSI",
)


def load(name):
    return ctypes.CDLL(name, mode=ctypes.RTLD_GLOBAL)


def main(libdir):
    load(os.path.join(os.getcwd(), "libSceSsl.prx"))
    load(os.path.join(os.getcwd(), "libSceVideoRecordingP.prx"))
    stub = load(os.path.join(libdir, "libSceTextToSpeech.prx"))

    for nid, expected in FORWARDS.items():
        function = getattr(stub, nid)
        function.restype = ctypes.c_int
        actual = function()
        if actual != expected:
            raise SystemExit(f"{nid}: got {actual}, expected {expected}")

    for nid in STUBS:
        function = getattr(stub, nid)
        function.restype = ctypes.c_int
        if function() != 0:
            raise SystemExit(f"{nid}: expected 0")


if __name__ == "__main__":
    main(sys.argv[1])
