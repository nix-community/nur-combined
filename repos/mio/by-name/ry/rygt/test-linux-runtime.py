import ctypes
import sys
from pathlib import Path

libraries = Path(sys.argv[1]).resolve()
kernel = ctypes.CDLL(str(libraries / "libkernel.prx"))
select = getattr(kernel, "T8fER+tIGgk")
select.argtypes = (ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p)
timeout = (ctypes.c_int64 * 2)(0, 0)
assert select(0, None, None, None, timeout) == 0

network = ctypes.CDLL(str(libraries / "libSceNet.prx"))
socket = getattr(network, "Q4qBuN-c0ZM")
socket.argtypes = (ctypes.c_char_p, ctypes.c_int, ctypes.c_int, ctypes.c_int)
close = getattr(network, "45ggEzakPJQ")
descriptor = socket(b"rygt-install-check", 2, 2, 17)
assert 0 <= descriptor < 1024, descriptor
try:
    read = (ctypes.c_uint64 * 16)()
    write = (ctypes.c_uint64 * 16)()
    slot, offset = divmod(descriptor, 64)
    bit = 1 << offset
    read[slot] = write[slot] = bit
    assert select(descriptor + 1, read, write, None, timeout) == 1
    assert read[slot] == 0
    assert write[slot] == bit
finally:
    assert close(descriptor) == 0

# Load the base renderer with immediate binding. Its controller dependency must
# resolve the Pad memory-probe implementation even on a headless builder.
ctypes.CDLL(str(libraries / "libSceVideoOut.prx"))
