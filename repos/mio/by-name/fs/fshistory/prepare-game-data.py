#!/usr/bin/env python3
"""Convert archived Flight Simulator media into FSHistory's packed data format."""

import argparse
import pathlib
import struct
import subprocess
import tempfile
import zipfile


def pack_files(destination, files):
    seen = set()
    with destination.open("wb") as output:
        for name, contents in sorted(files, key=lambda item: item[0].lower()):
            name = name.lower()
            encoded_name = name.encode("ascii")
            if len(encoded_name) > 255:
                raise ValueError(f"filename is too long for FSHistory: {name}")
            if name in seen:
                raise ValueError(f"duplicate game data file: {name}")
            seen.add(name)
            output.write(encoded_name.ljust(256, b"\0"))
            output.write(struct.pack("<i", len(contents)))
            output.write(contents)


def zip_file(archive, wanted_name):
    with zipfile.ZipFile(archive) as source:
        matches = [
            name
            for name in source.namelist()
            if pathlib.PurePosixPath(name).name.lower() == wanted_name.lower()
        ]
        if len(matches) != 1:
            raise ValueError(f"expected one {wanted_name} in {archive}, found {len(matches)}")
        return source.read(matches[0])


def extract_fs2_image(archive, workdir):
    subprocess.run(
        ["7z", "x", "-y", f"-o{workdir}", str(archive)],
        check=True,
        stdout=subprocess.DEVNULL,
    )
    images = list(pathlib.Path(workdir).rglob("disk1.img"))
    if len(images) != 1:
        raise ValueError(f"expected one disk1.img in {archive}, found {len(images)}")
    image = images[0].read_bytes()
    if len(image) < 512:
        raise ValueError("FS2 archive disk image is shorter than its boot sector")
    bytes_per_sector = struct.unpack_from("<H", image, 11)[0]
    total_sectors = struct.unpack_from("<H", image, 19)[0]
    if not total_sectors:
        total_sectors = struct.unpack_from("<I", image, 32)[0]
    image_size = bytes_per_sector * total_sectors
    if bytes_per_sector != 512 or image_size <= 0 or image_size > len(image):
        raise ValueError("FS2 image has an invalid BPB size")
    # The archived media is physically 360 KB although its BPB describes the
    # 160 KB filesystem. Keep the whole disk image so the BIOS sees its actual
    # 360 KB geometry; trimming it breaks the FSHistory boot sequence.
    return image


def read_fat12_image(image):
    if len(image) < 512:
        raise ValueError("FS4 floppy image is shorter than its boot sector")
    bytes_per_sector = struct.unpack_from("<H", image, 11)[0]
    sectors_per_cluster = image[13]
    reserved_sectors = struct.unpack_from("<H", image, 14)[0]
    fat_count = image[16]
    root_entries = struct.unpack_from("<H", image, 17)[0]
    sectors_per_fat = struct.unpack_from("<H", image, 22)[0]
    if bytes_per_sector != 512 or not sectors_per_cluster or not fat_count or not sectors_per_fat:
        raise ValueError("FS4 floppy image has an invalid FAT12 BPB")

    root_sector = reserved_sectors + fat_count * sectors_per_fat
    root_offset = root_sector * bytes_per_sector
    root_size = root_entries * 32
    data_offset = (root_sector + (root_size + bytes_per_sector - 1) // bytes_per_sector) * bytes_per_sector
    fat_offset = reserved_sectors * bytes_per_sector
    fat = image[fat_offset : fat_offset + sectors_per_fat * bytes_per_sector]
    cluster_size = sectors_per_cluster * bytes_per_sector
    files = []

    for position in range(root_offset, root_offset + root_size, 32):
        entry = image[position : position + 32]
        if entry[0] == 0:
            break
        attributes = entry[11]
        if entry[0] == 0xE5 or attributes & 0x18:
            continue
        stem = entry[:8].decode("ascii").rstrip()
        extension = entry[8:11].decode("ascii").rstrip()
        name = f"{stem}.{extension}" if extension else stem
        remaining = struct.unpack_from("<I", entry, 28)[0]
        cluster = struct.unpack_from("<H", entry, 26)[0]
        contents = bytearray()
        visited = set()

        while cluster >= 2 and cluster < 0xFF8 and remaining > len(contents):
            if cluster in visited:
                raise ValueError(f"FAT loop while reading {name}")
            visited.add(cluster)
            start = data_offset + (cluster - 2) * cluster_size
            contents.extend(image[start : start + cluster_size])
            fat_index = cluster + cluster // 2
            if fat_index + 1 >= len(fat):
                raise ValueError(f"invalid FAT chain while reading {name}")
            value = fat[fat_index] | (fat[fat_index + 1] << 8)
            cluster = value >> 4 if cluster & 1 else value & 0x0FFF

        if len(contents) < remaining:
            raise ValueError(f"truncated FAT file: {name}")
        files.append((name, bytes(contents[:remaining])))

    return files


def fs4_files(archive):
    files = []
    with zipfile.ZipFile(archive) as source:
        images = [
            name
            for name in source.namelist()
            if pathlib.PurePosixPath(name).suffix.lower() in {".ima", ".img"}
        ]
        if len(images) != 2:
            raise ValueError(f"expected two FS4 floppy images, found {len(images)}")
        for name in sorted(images):
            files.extend(read_fat12_image(source.read(name)))
    return files


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--fs1", type=pathlib.Path, required=True)
    parser.add_argument("--fs2", type=pathlib.Path, required=True)
    parser.add_argument("--fs3", type=pathlib.Path, required=True)
    parser.add_argument("--fs4", type=pathlib.Path, required=True)
    parser.add_argument("--out", type=pathlib.Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)

    # FS105.IMG is byte-identical to FSHistory's expected FS1 image.
    fs1_image = zip_file(args.fs1, "FS105.IMG")
    pack_files(args.out / "fs1.fs", [("fs1.img", fs1_image)])

    # Archive item 000307 is Flight Simulator 2.0, distributed as a 360 KB
    # image whose BPB describes its filesystem layout.
    with tempfile.TemporaryDirectory() as workdir:
        fs2_image = extract_fs2_image(args.fs2, workdir)
    pack_files(args.out / "fs2.fs", [("fs2.img", fs2_image)])

    # The v3.0 archive provides the installed game files in floppy/.
    with zipfile.ZipFile(args.fs3) as source:
        fs3_files = [
            (pathlib.PurePosixPath(name).name, source.read(name))
            for name in source.namelist()
            if "/floppy/" in name.lower()
            and not pathlib.PurePosixPath(name).suffix.lower() in {".ima", ".img"}
            and not name.endswith("/")
        ]
    if not fs3_files:
        raise ValueError("no FS3 installed files found in archive")
    pack_files(args.out / "fs3.fs", fs3_files)

    # The official v4.0b archive stores its installed files across two FAT12
    # floppies. FSHistory loads these files directly, without a DOS installer.
    pack_files(args.out / "fs4.fs", fs4_files(args.fs4))


if __name__ == "__main__":
    main()
