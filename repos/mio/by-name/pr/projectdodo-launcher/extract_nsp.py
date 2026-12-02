#!/usr/bin/env python3
"""Best-effort local NSP extraction glue for Project Dodo; all game data stays in user state."""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def run(command):
    result = subprocess.run(command, text=True, capture_output=True)
    if result.returncode:
        detail = (result.stderr or result.stdout).strip().splitlines()
        raise RuntimeError(detail[-1] if detail else f"command failed: {command[0]}")
    return result.stdout


def title_key_map(path):
    keys = {}
    if not path.is_file():
        return keys
    for line in path.read_text(errors="replace").splitlines():
        match = re.match(r"\s*([0-9a-fA-F]{32})\s*=\s*([0-9a-fA-F]{32})\s*$", line)
        if match:
            keys[match.group(1).lower()] = match.group(2).lower()
    return keys


def nca_info(hactool, keys_file, title_keys, nca):
    output = run([hactool, "-i", "-k", str(keys_file), "--suppresskeys", str(nca)])
    title = re.search(r"Title ID:\s*([0-9a-fA-F]{16})", output)
    kind = re.search(r"Content Type:\s*([A-Za-z]+)", output)
    rights = re.search(r"Rights ID:\s*([0-9a-fA-F]{32})", output)
    extra = []
    if rights and rights.group(1).lower() in title_keys:
        extra.append(f"--titlekey={title_keys[rights.group(1).lower()]}")
    return (title.group(1).lower() if title else "", kind.group(1).lower() if kind else "", extra)


def extract_container(hactool, keys_file, title_keys, nsp, destination):
    destination.mkdir(parents=True, exist_ok=True)
    run([hactool, "-t", "pfs0", "-k", str(keys_file), "--suppresskeys", f"--outdir={destination}", str(nsp)])
    candidates = []
    for nca in destination.rglob("*.nca"):
        try:
            title, kind, extra = nca_info(hactool, keys_file, title_keys, nca)
        except RuntimeError:
            continue
        if title and kind == "program":
            candidates.append((title, nca, extra))
    if not candidates:
        raise RuntimeError(f"No readable Program NCA found in {nsp}; check that the supplied keys match this dump.")
    return candidates


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", required=True, type=Path)
    parser.add_argument("--update", type=Path)
    parser.add_argument("--keys", required=True, type=Path, help="prod.keys file or a directory containing prod.keys and title.keys")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--hactool", default="hactool")
    args = parser.parse_args()

    keys_file = args.keys / "prod.keys" if args.keys.is_dir() else args.keys
    title_file = (args.keys / "title.keys") if args.keys.is_dir() else args.keys.with_name("title.keys")
    if not args.base.is_file() or not keys_file.is_file():
        raise RuntimeError("The base NSP and prod.keys must both be readable files.")
    if args.update and not args.update.is_file():
        raise RuntimeError("The update NSP must be a readable file.")

    stamp = args.out / ".projectdodo-inputs"
    signature = "\n".join(
        f"{p.resolve()}:{p.stat().st_size}:{p.stat().st_mtime_ns}"
        for p in (args.base, args.update, keys_file, title_file)
        if p is not None and p.exists()
    )
    if (args.out / "exefs" / "main").is_file() and (args.out / "romfs").is_dir() and stamp.is_file() and stamp.read_text() == signature:
        print(args.out)
        return

    shutil.rmtree(args.out, ignore_errors=True)
    args.out.mkdir(parents=True)
    title_keys = title_key_map(title_file)
    with tempfile.TemporaryDirectory(prefix="projectdodo-nsp-") as temporary:
        work = Path(temporary)
        base = extract_container(args.hactool, keys_file, title_keys, args.base, work / "base")
        # ACNH's application and patch title IDs differ by the Switch update offset 0x800.
        base_id = 0x01006F8002326000
        base_program = next((item for item in base if int(item[0], 16) & ~0x800 == base_id), None)
        if base_program is None:
            raise RuntimeError("The base NSP does not contain Animal Crossing: New Horizons (title ID 01006F8002326000).")
        selected = base_program[1]
        options = list(base_program[2])
        if args.update:
            updates = extract_container(args.hactool, keys_file, title_keys, args.update, work / "update")
            update = next((item for item in updates if int(item[0], 16) & ~0x800 == base_id), None)
            if update is None:
                raise RuntimeError("No update Program NCA matching the base NSP was found.")
            selected = update[1]
            options = update[2]
            options.extend([f"--basenca={base_program[1]}"])
        run([
            args.hactool,
            "-k", str(keys_file),
            "--suppresskeys",
            *options,
            f"--exefsdir={args.out / 'exefs'}",
            f"--romfsdir={args.out / 'romfs'}",
            str(selected),
        ])
    if not (args.out / "exefs" / "main").is_file() or not (args.out / "romfs").is_dir():
        raise RuntimeError("hactool finished, but did not produce the exefs/main and romfs layout Project Dodo expects.")
    stamp.write_text(signature)
    print(args.out)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as error:
        print(f"Project Dodo NSP extraction: {error}", file=sys.stderr)
        sys.exit(1)
