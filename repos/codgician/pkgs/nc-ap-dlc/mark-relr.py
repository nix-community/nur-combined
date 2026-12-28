"""Ask for the symbol version GLIBC_ABI_DT_RELR in place of the unused GLIBC_2.8.

glibc refuses to load a library with DT_RELR relocations unless it asks for this
version, and ChromeOS's linker leaves the request out.
"""

import struct
import sys

from elftools.elf.elffile import ELFFile

OLD, NEW = b"GLIBC_2.8", b"GLIBC_ABI_DT_RELR"


def elf_hash(name):
    value = 0
    for byte in name:
        value = (value << 4) + byte
        value = (value ^ (value & 0xF0000000) >> 24) & 0x0FFFFFFF
    return value


with open(sys.argv[1], "r+b") as file:
    elf = ELFFile(file)
    needs = elf.get_section_by_name(".gnu.version_r")
    names = elf.get_section_by_name(".dynstr").data()
    uses = elf.get_section_by_name(".gnu.version").data()

    # An Elf64_Vernaux: hash, flags, index, name, next.
    entries = needs.data()
    start = entries.index(struct.pack("<IH", elf_hash(OLD), 0))
    _, _, index, name, _ = struct.unpack_from("<IHHII", entries, start)
    assert names[name:].startswith(OLD + b"\0")
    assert index not in struct.unpack(f"<{len(uses) // 2}H", uses), "still in use"

    file.seek(needs["sh_offset"] + start)
    file.write(struct.pack("<I", elf_hash(NEW)))
    file.seek(needs["sh_offset"] + start + 8)
    file.write(struct.pack("<I", names.index(NEW + b"\0")))
