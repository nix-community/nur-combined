#!/usr/bin/env python3
import struct
import sys

from ElfFixture import make_elf


def make_self(elf, encrypted=False, version_tail=None):
    elf = bytearray(elf)
    phoff = struct.unpack_from("<Q", elf, 0x20)[0]
    phentsize = struct.unpack_from("<H", elf, 0x36)[0]
    phnum = struct.unpack_from("<H", elf, 0x38)[0]
    if phoff != 0x40 or phentsize != 56:
        raise SystemExit("unexpected fixture ELF program headers")

    version_index = phnum - 1 if version_tail is not None else None
    if version_tail is not None:
        struct.pack_into("<IIQQQQQQ", elf, phoff + version_index * phentsize,
                         0x6fffff01, 4, 0x1000, 0, 0,
                         len(version_tail), len(version_tail), 0x10)

    segments = []
    for index in range(phnum):
        base = phoff + index * phentsize
        offset = struct.unpack_from("<Q", elf, base + 0x08)[0]
        size = struct.unpack_from("<Q", elf, base + 0x20)[0]
        segments.append(None if index == version_index else (offset, size))

    elf_offset = 32 + phnum * 32
    body_offset = 0x2000
    image = bytearray(body_offset + len(elf) + (len(version_tail) if version_tail else 0))
    struct.pack_into("<4sIHH", image, 0, b"O\x15=\x1d", 0x12010100, 0x101, 0)
    struct.pack_into("<Q", image, 16, body_offset)
    struct.pack_into("<H", image, 24, phnum)
    for index, segment in enumerate(segments):
        if segment is None:
            continue
        offset, size = segment
        properties = 0x800 | (index << 20)
        if encrypted and index == 0:
            properties |= 0x2
        struct.pack_into("<QQQ", image, 32 + index * 32,
                         properties, body_offset + offset, size)
    image[elf_offset:elf_offset + len(elf)] = elf
    image[body_offset:body_offset + len(elf)] = elf
    if version_tail is not None:
        image[body_offset + len(elf):body_offset + len(elf) + len(version_tail)] = version_tail
    return image


def main():
    elf = bytes(make_elf("test_nid"))
    version_tail = b"GT7-VERSION-TAIL0123456789abcdef"
    open(sys.argv[1], "wb").write(elf)
    open(sys.argv[2], "wb").write(make_self(elf))
    open(sys.argv[3], "wb").write(make_self(elf, encrypted=True))
    open(sys.argv[4], "wb").write(make_self(elf, version_tail=version_tail))


if __name__ == "__main__":
    main()
