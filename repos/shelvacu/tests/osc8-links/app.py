"""Runs inside a pane and writes whatever the harness sends it, byte for byte."""

import os
import struct
import sys
import tty

ctl, name = sys.argv[1], sys.argv[2]
tty.setraw(0)
inp = os.open(os.path.join(ctl, name + ".in"), os.O_RDONLY)
ack = os.open(os.path.join(ctl, name + ".ack"), os.O_WRONLY)


def read_exact(n):
    buf = b""
    while len(buf) < n:
        chunk = os.read(inp, n - len(buf))
        if not chunk:
            sys.exit(0)
        buf += chunk
    return buf


while True:
    (n,) = struct.unpack("<I", read_exact(4))
    data = read_exact(n)
    view = memoryview(data)
    while view:
        view = view[os.write(1, view) :]
    os.write(ack, b"k")
