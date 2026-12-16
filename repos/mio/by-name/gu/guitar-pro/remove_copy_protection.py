#!/usr/bin/env python3
"""Remove Guitar Pro 8's copy protection (trial/activation gate).

GuitarPro.exe (PE32+) keeps licence-activation state in a global. The
accessor that callers branch on to decide "licence valid / activated" is
a small state-dependent bool getter inside .text:

    xor eax, eax                       ; 33 c0
    cmp  DWORD PTR [rip+disp32], eax   ; 39 05 bc 2d 27 02  (-> activation flag)
    setne al                           ; 0f 95 c0
    ret                                ; c3

Its sibling getter already hard-returns 1 (`b8 01 00 00 00 c3`), i.e.
"activated/ok" is the 1 idiom in this accessor cluster, and its callers
branch on the result to gate the checkRegisteredLicenceValidity /
trial-expired / "Enter your license" dialog paths.

Strategy: the getter's pre-patch byte sequence is unique in the binary,
so we locate it by signature search confined to the .text section and
require exactly one hit. We then rewrite it to a constant-1 getter
(`mov eax, 1; ret` padded with nops to keep the 12-byte length), forcing
"activated" regardless of runtime state. Locating by signature (rather
than by a hard-coded offset) means a future build that moves or reshapes
the function fails the patch loudly instead of corrupting a different
instruction. Idempotent: if the patched bytes are already present we
succeed and change nothing.
"""

import struct
import sys

# Pre-patch getter: xor eax,eax ; cmp [flag],eax ; setne al ; ret  (12 bytes)
ORIGINAL = bytes.fromhex("33c03905bc2d27020f95c0c3")
# Post-patch: mov eax, 1 ; ret ; nop * 6  (same 12-byte length)
PATCHED = bytes.fromhex("b801000000c3909090909090")
TEXT_NAME = b".text"


def fail(msg: str) -> None:
    print(f"remove-copy-protection: {msg}", file=sys.stderr)
    sys.exit(1)


def find_all(data: bytes, needle: bytes) -> list[int]:
    out = []
    i = data.find(needle)
    while i != -1:
        out.append(i)
        i = data.find(needle, i + 1)
    return out


def text_raw_range(data: bytes) -> tuple[int, int]:
    """Return (rawptr, rawsize) of the .text section via the PE section table.

    The section table (and its offsets) follow the standard PE layout even
    in this binary; only the optional header's ImageBase field is quirky,
    so we avoid it entirely and work from the section table.
    """
    if data[:2] != b"MZ":
        fail("not a PE file (missing MZ header)")
    pe_off = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe_off : pe_off + 4] != b"PE\0\0":
        fail("not a PE file (missing PE signature)")
    coff_off = pe_off + 4
    n_sections = struct.unpack_from("<H", data, coff_off + 2)[0]
    opt_size = struct.unpack_from("<H", data, coff_off + 16)[0]
    sec_off = pe_off + 4 + 20 + opt_size
    for i in range(n_sections):
        base = sec_off + i * 40
        name = data[base : base + 8].rstrip(b"\0")
        if name == TEXT_NAME:
            vsize, vaddr, rawsize, rawptr = struct.unpack_from("<IIII", data, base + 8)
            if rawsize == 0:
                fail(".text section has no raw data")
            return rawptr, rawsize
    fail("no .text section found in the PE section table")


def main() -> None:
    if len(sys.argv) != 2:
        fail(f"usage: {sys.argv[0]} <path/to/GuitarPro.exe>")
    path = sys.argv[1]
    try:
        with open(path, "rb") as f:
            data = bytearray(f.read())
    except OSError as e:
        fail(f"cannot read {path}: {e}")

    rawptr, rawsize = text_raw_range(data)
    text = data[rawptr : rawptr + rawsize]

    orig_sites = find_all(text, ORIGINAL)
    if len(orig_sites) == 1:
        off = rawptr + orig_sites[0]
    elif len(orig_sites) == 0:
        patched_sites = find_all(text, PATCHED)
        if len(patched_sites) == 1:
            print(
                "already patched "
                f"(.text, file offset {rawptr + patched_sites[0]:#x}); nothing to do"
            )
            return
        if len(patched_sites) > 1:
            fail("patched pattern found more than once in .text (ambiguous)")
        fail(
            "neither the original nor the patched getter signature was found "
            "in .text; the licence-validity function has moved or changed, "
            "re-identify the target before patching"
        )
    else:
        fail(
            f"original getter signature found {len(orig_sites)} times in .text "
            "(expected exactly 1); re-identify the target before patching"
        )

    data[off : off + len(PATCHED)] = PATCHED
    try:
        with open(path, "wb") as f:
            f.write(data)
    except OSError as e:
        fail(f"cannot write {path}: {e}")

    print(
        f"patched licence-validity getter (.text, file offset {off:#x}): "
        f"{ORIGINAL.hex()} -> {PATCHED.hex()}"
    )


if __name__ == "__main__":
    main()
