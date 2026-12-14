import ctypes
import os
import sys
from pathlib import Path

# The builder has no display. The renderer would otherwise start its window thread, fail to
# create the SDL window and never finish initializing.
os.environ["RYTY_HEADLESS"] = "1"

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
video_out = ctypes.CDLL(str(libraries / "libSceVideoOut.prx"))


class Ps4VideoOutMode(ctypes.Structure):
    _fields_ = [
        ("size", ctypes.c_uint32),
        ("encoding", ctypes.c_uint8),
        ("range", ctypes.c_uint8),
        ("colorimetry", ctypes.c_uint8),
        ("depth", ctypes.c_uint8),
        ("refresh_rate", ctypes.c_uint64),
        ("resolution", ctypes.c_uint64),
        ("reserved", ctypes.c_uint8 * 8),
    ]


mode = Ps4VideoOutMode()
mode_set_any = getattr(video_out, "pjkDsgxli6c")
mode_set_any.argtypes = (ctypes.POINTER(Ps4VideoOutMode), ctypes.c_uint32)
mode_set_any.restype = None
mode_set_any(ctypes.byref(mode), ctypes.sizeof(mode))
mode_bytes = bytes(mode)
assert mode.size == ctypes.sizeof(mode)
assert mode_bytes[4:] == b"\xff" * (ctypes.sizeof(mode) - 4)

# A size below the 4-byte size field: the call still stores the size there and leaves the rest
# of the struct as it was.
for size in range(ctypes.sizeof(ctypes.c_uint32)):
    ctypes.memset(ctypes.byref(mode), 0xA5, ctypes.sizeof(mode))
    mode_set_any(ctypes.byref(mode), size)
    assert bytes(mode) == size.to_bytes(4, "little") + b"\xa5" * (ctypes.sizeof(mode) - 4)


class Ps4VideoOutBufferAttribute(ctypes.Structure):
    _fields_ = [
        ("pixel_format", ctypes.c_uint32),
        ("tiling_mode", ctypes.c_uint32),
        ("aspect_ratio", ctypes.c_uint32),
        ("width", ctypes.c_uint32),
        ("height", ctypes.c_uint32),
        ("pitch_in_pixel", ctypes.c_uint32),
        ("option", ctypes.c_uint32),
        ("reserved0", ctypes.c_uint32),
        ("reserved1", ctypes.c_uint64),
    ]


attribute = Ps4VideoOutBufferAttribute()
assert ctypes.sizeof(attribute) == 40
set_buffer_attribute = getattr(video_out, "i6-sR91Wt-4")
set_buffer_attribute.argtypes = (
    ctypes.POINTER(Ps4VideoOutBufferAttribute),
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
    ctypes.c_uint32,
)
set_buffer_attribute.restype = None
set_buffer_attribute(ctypes.byref(attribute), 0x88000000, 1, 0, 1920, 1080, 0)
assert (attribute.pixel_format, attribute.tiling_mode, attribute.aspect_ratio) == (
    0x88000000,
    1,
    0,
)
assert (attribute.width, attribute.height, attribute.pitch_in_pixel) == (1920, 1080, 0)
assert (attribute.option, attribute.reserved0, attribute.reserved1) == (0, 0, 0)

# Audio3d uses the same AudioOut ports as the executable. Publish the real
# AudioOut exports to the loader scope, as loading GT7's dependencies does.
os.environ["SDL_AUDIODRIVER"] = "dummy"
audio_out = ctypes.CDLL(str(libraries / "libSceAudioOut.prx"), mode=ctypes.RTLD_GLOBAL)
audio_3d = ctypes.CDLL(str(libraries / "libSceAudio3d.prx"))
defaults = getattr(audio_3d, "Im+jOoa5WAI")
defaults.argtypes = (ctypes.c_void_p,)
parameters = (ctypes.c_uint64 * 4)()
assert defaults(ctypes.byref(parameters)) == 0
assert parameters[0] == 0x20

initialize = getattr(audio_3d, "UmCvjSmuZIw")
initialize.argtypes = (ctypes.c_int64,)
assert initialize(1) < 0
assert initialize(0) == 0
port = ctypes.c_uint32()
port_open = getattr(audio_3d, "XeDDK0xJWQA")
port_open.argtypes = (ctypes.c_int32, ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint32))
assert port_open(0xFF, ctypes.byref(parameters), ctypes.byref(port)) == 0

output_open = getattr(audio_3d, "ucEsi62soTo")
output_open.argtypes = (ctypes.c_uint32, ctypes.c_int32, ctypes.c_int32, ctypes.c_int32,
                       ctypes.c_uint32, ctypes.c_uint32, ctypes.c_uint32)
handle = output_open(port.value, 0xFF, 0, 0, 256, 48000, 1)
assert handle > 0, handle
assert getattr(audio_3d, "pZlOm1aF3aA")(handle) == 0
assert getattr(audio_3d, "WW1TS2iz5yc")() == 0
