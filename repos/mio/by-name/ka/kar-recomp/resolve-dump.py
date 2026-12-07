#!/usr/bin/env python3
"""Resolve a kar-recomp game dump (.nup, .nx, loose exefs/+romfs/, or a directory holding one)
and optionally extract its ExeFS (+ required AOT NROs) or shader RomFS directories.

Delegates dump parsing, version detection, and RomFS validation to upstream kar-recomp modules.
"""

from __future__ import annotations

import argparse
import shutil
import sys
from pathlib import Path


def resolve_source(src: Path, find_game, is_nup, is_nx) -> tuple[str, Path, Path]:
    if src.is_file():
        if is_nup(src):
            return "nup", src, src
        if is_nx(src):
            return "nx", src, src
        raise SystemExit(f"gameDump {src} is neither a .nup nor a .nx package")

    if not src.is_dir():
        raise SystemExit(f"gameDump {src} does not exist")

    # First check loose exefs/main + romfs/ (or romfs as .nup) up to 2 levels deep.
    try:
        exefs, romfs = find_game(src)
        return "loose", exefs, romfs
    except Exception:
        pass

    # Otherwise look for a single .nup or .nx package inside the dump directory (e.g. fetchtorrent output).
    packages: list[tuple[str, Path]] = []
    for depth in range(1, 4):
        pattern = "/".join(["*"] * depth)
        for p in sorted(src.glob(pattern)):
            if not p.is_file():
                continue
            if is_nup(p):
                packages.append(("nup", p))
            elif is_nx(p):
                packages.append(("nx", p))
        if packages:
            break

    if len(packages) == 1:
        kind, pkg = packages[0]
        return kind, pkg, pkg
    if len(packages) > 1:
        listed = ", ".join(str(p) for _, p in packages)
        raise SystemExit(f"gameDump {src} contains multiple .nup/.nx packages: {listed}")
    raise SystemExit(f"gameDump {src} contains neither loose exefs/+romfs/ nor a .nup/.nx package")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", type=Path, required=True, help="kar-recomp source root")
    ap.add_argument("--src", type=Path, required=True, help="gameDump file or directory")
    ap.add_argument("--runtime", type=Path, default=None, help="kar runtime binary (only needed for .nx dumps)")
    ap.add_argument("--print-romfs", action="store_true", help="print resolved RomFS path (unpacking shader dirs for .nx if --unpack-dir is given)")
    ap.add_argument("--unpack-dir", type=Path, default=None, help="scratch directory for unpacking .nx shader dirs")
    ap.add_argument("--extract-exefs", type=Path, default=None, help="extract and validate ExeFS (+ AOT NROs) into DIR")
    args = ap.parse_args()

    root = args.root.resolve()
    for p in (root / "tools", root / "tools/prepare", root / "recomp"):
        if str(p) not in sys.path:
            sys.path.insert(0, str(p))

    import gamesource
    import nup as nup_mod
    import title_config
    import versions

    title = title_config.load_title(root)
    kind, exefs_src, romfs_src = resolve_source(args.src.resolve(), gamesource.find_game, nup_mod.is_nup, gamesource.is_nx)

    if args.extract_exefs is not None:
        dest = args.extract_exefs.resolve()
        dest.mkdir(parents=True, exist_ok=True)
        aot_nros = [(n.romfs_path, n.exefs_name, n.required) for n in title.modules.aot_nros]

        if kind == "nup":
            pkg = nup_mod.Nup(exefs_src)
            pkg.extract("exefs", dest)
            rom_files = pkg.files("romfs")
            gamesource.validate_required_romfs(romfs_src, rom_files, title)
            for romfs_rel, exefs_name, required in aot_nros:
                if romfs_rel in rom_files:
                    (dest / exefs_name).write_bytes(pkg.read(rom_files[romfs_rel]))
                elif required:
                    raise SystemExit(f"missing required AOT module {romfs_rel} in {exefs_src}")
        elif kind == "nx":
            if args.runtime is None:
                raise SystemExit("--runtime is required to unpack .nx game dumps")
            gamesource.unpack(args.runtime.parent, exefs_src, dest.parent, "exefs")
            if dest.parent / "exefs" != dest:
                for f in (dest.parent / "exefs").iterdir():
                    shutil.copy2(f, dest / f.name)
            for romfs_rel, exefs_name, required in aot_nros:
                pack_dir = dest.parent / "nx-aot"
                gamesource.unpack(args.runtime.parent, romfs_src, pack_dir, f"romfs/{romfs_rel}")
                src_nro = pack_dir / "romfs" / romfs_rel
                if src_nro.is_file():
                    shutil.copy2(src_nro, dest / exefs_name)
                elif required:
                    raise SystemExit(f"missing required AOT module {romfs_rel} in {romfs_src}")
        else:
            for f in sorted(exefs_src.iterdir()):
                if f.is_file() and not f.name.startswith("."):
                    shutil.copy2(f, dest / f.name)
            if romfs_src.is_file() and nup_mod.is_nup(romfs_src):
                pkg = nup_mod.Nup(romfs_src)
                rom_files = pkg.files("romfs")
                gamesource.validate_required_romfs(romfs_src, rom_files, title)
                for romfs_rel, exefs_name, required in aot_nros:
                    if romfs_rel in rom_files:
                        (dest / exefs_name).write_bytes(pkg.read(rom_files[romfs_rel]))
                    elif required:
                        raise SystemExit(f"missing required AOT module {romfs_rel} in {romfs_src}")
            else:
                gamesource.validate_required_romfs(romfs_src, None, title)
                for romfs_rel, exefs_name, required in aot_nros:
                    src_nro = romfs_src / romfs_rel
                    if src_nro.is_file():
                        shutil.copy2(src_nro, dest / exefs_name)
                    elif required:
                        raise SystemExit(f"missing required AOT module {romfs_rel} in {romfs_src}")

        ver = versions.detect(dest)
        print(
            f"verified {title.name} {ver.name} (v{ver.number}, modules: {', '.join(versions.modules(dest))})",
            file=sys.stderr,
        )

    if args.print_romfs:
        if kind == "nx" and args.unpack_dir is not None:
            if args.runtime is None:
                raise SystemExit("--runtime is required to unpack .nx game dumps")
            unpacked = gamesource.loose_romfs(args.runtime.parent, romfs_src, args.unpack_dir, *title.shaders.shader_dirs)
            print(unpacked)
        else:
            print(romfs_src)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
