import struct
import sys

# Turn ElfFixture's ELF into one shaped like a PS4 executable: its PT_INTERP
# names the console's FreeBSD loader, at /libexec/ld-elf.so.1. A Linux port
# must replace that entry rather than keep it next to its own PT_INTERP, since
# the kernel executes the first one it finds.
source, output = sys.argv[1:3]
image = bytearray(open(source, "rb").read())
base = 0x400000

interp = b"/libexec/ld-elf.so.1\0"
image[0x900:0x900 + len(interp)] = interp
# Program header slot 2 is unused by ElfFixture (PT_NOTE with an empty body).
struct.pack_into("<IIQQQQQQ", image, 64 + 2 * 56, 3, 4, 0x900,
                 base + 0x900, base + 0x900, len(interp), len(interp), 1)

open(output, "wb").write(image)
