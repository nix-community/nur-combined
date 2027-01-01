import re
import struct
import subprocess
import sys
from collections import Counter
from pathlib import Path


executable = Path(sys.argv[1]).read_bytes()
pe_offset, = struct.unpack_from("<I", executable, 0x3C)
if not executable.startswith(b"MZ") or executable[pe_offset:pe_offset + 6] != b"PE\0\0\x64\x86":
    sys.exit("Expected a Windows x86-64 executable")

# DXBC containers start with a magic value, a 16-byte checksum, and version 1.
profiles = Counter()
for match in re.finditer(rb"DXBC.{16}\x01\x00\x00\x00", executable, re.DOTALL):
    start = match.start()
    size, chunk_count = struct.unpack_from("<II", executable, start + 24)
    if not 32 + 4 * chunk_count <= size <= len(executable) - start:
        continue
    shader = executable[start:start + size]
    result = subprocess.run(
        ["vkd3d-compiler", "-x", "dxbc-tpf", "-b", "d3d-asm", "--formatting=-colour", "-"],
        input=shader,
        stdout=subprocess.PIPE,
        check=True,
    )
    profiles[result.stdout.splitlines()[0].decode()] += 1

# GPUI emits eight vertex and eight pixel shaders. Two vertex shaders can
# share the same embedded bytecode when the compiler deduplicates them.
if profiles["vs_4_1"] < 7 or profiles["ps_4_1"] < 8:
    sys.exit(f"Missing embedded GPUI shaders. Found {dict(profiles)}")
print(f"Decoded embedded GPUI shaders {dict(profiles)}")
