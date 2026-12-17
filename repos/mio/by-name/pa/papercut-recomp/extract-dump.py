#!/usr/bin/env python3
"""Extract Snipperclips (v1.0.0 Plus or v1.1.0 update + Plus DLC) into exefs, romfs, and aoc."""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

KNOWN_MAIN_BUILD_IDS = {
    "93A98177F8BC854F90A34B2947FDDAF200000000": "1.0.0-plus",
    "F8BD16F83B79B9DE1DD39CB9DFB9244B00000000": "1.1.0",
}


def run(command, env=None):
    print("+", " ".join(str(arg) for arg in command), flush=True)
    result = subprocess.run(
        [str(arg) for arg in command],
        text=True,
        capture_output=True,
        env=env,
    )
    if result.returncode:
        detail = (result.stderr or result.stdout).strip().splitlines()
        message = detail[-1] if detail else f"command failed: {command[0]}"
        raise RuntimeError(message)
    return result.stdout


def decompress(path, work, keys, title_keys):
    if path.suffix.lower() != ".nsz":
        return path

    output = work / "decompressed"
    output.mkdir(parents=True, exist_ok=True)
    home = work / "nsz-home"
    switch = home / ".switch"
    switch.mkdir(parents=True, exist_ok=True)
    prod_keys = switch / "prod.keys"
    if not prod_keys.exists():
        os.symlink(keys, prod_keys)
    title_file = switch / "title.keys"
    if not title_file.exists():
        if title_keys:
            os.symlink(title_keys, title_file)
        else:
            title_file.touch()

    env = dict(os.environ, HOME=str(home), TERM="xterm-256color")
    subprocess.run(
        ["nsz", "-D", "-o", str(output), str(path)],
        check=True,
        env=env,
    )
    candidates = sorted(output.glob("*.nsp"))
    if len(candidates) != 1:
        raise RuntimeError(
            f"nsz produced {len(candidates)} NSP files for {path}; expected one"
        )
    return candidates[0]


def unpack(path, output, keys, env):
    output.mkdir(parents=True, exist_ok=True)
    run(["nstool", "-k", keys, "-t", "pfs0", "-x", output, path], env=env)
    return sorted(output.glob("*.nca")), sorted(output.glob("*.tik"))


def prepare_nstool_home(work, title_keys):
    home = work / "nstool-home"
    switch = home / ".switch"
    switch.mkdir(parents=True, exist_ok=True)
    target = switch / "title.keys"
    if title_keys:
        shutil.copyfile(title_keys, target)
        target.chmod(0o600)
    else:
        target.touch()
    return dict(os.environ, HOME=str(home)), target


def add_ticket_keys(tickets, keys, env, title_file):
    known = set()
    for line in title_file.read_text().splitlines():
        if line.strip() and not line.lstrip().startswith(";"):
            known.add(line.split("=", 1)[0].strip().lower())

    additions = []
    for ticket in tickets:
        text = run(["nstool", "-k", keys, ticket], env=env)
        title_key = re.search(
            r"Title Key:.*?Data:\s*\n\s*([0-9a-fA-F]{32})", text, re.DOTALL
        )
        rights_id = re.search(r"RightsId:\s*\n\s*([0-9a-fA-F]{32})", text)
        if title_key and rights_id and rights_id.group(1).lower() not in known:
            additions.append(
                f"{rights_id.group(1).lower()} = {title_key.group(1).lower()}"
            )
            known.add(rights_id.group(1).lower())
    if additions:
        with title_file.open("a") as stream:
            stream.write("\n".join(additions) + "\n")


def probe_nca(nca, keys, env, ticket=None):
    command = ["nstool", "-k", keys]
    if ticket:
        command += ["--tik", ticket]
    try:
        text = run([*command, nca], env=env)
    except RuntimeError:
        return "", "", ""

    kind = re.search(r"Content Type:\s+(\w+)", text)
    rights = re.search(r"RightsId:\s+([0-9A-Fa-f]{32})", text)
    prog_id = re.search(r"ProgID:\s+0x([0-9A-Fa-f]{16})", text)
    return (
        kind.group(1).lower() if kind else "",
        rights.group(1).lower() if rights else "",
        prog_id.group(1).lower() if prog_id else "",
    )


def find_nca(ncas, tickets, keys, env, wanted_kind):
    for nca in ncas:
        for ticket in [None, *tickets]:
            kind, rights, prog_id = probe_nca(nca, keys, env, ticket)
            if kind == wanted_kind:
                matched_tik = (
                    next(
                        (
                            item
                            for item in tickets
                            if item.name.lower().startswith(rights)
                        ),
                        None,
                    )
                    if rights
                    else None
                )
                return {
                    "path": nca,
                    "ticket": matched_tik,
                    "prog_id": prog_id,
                }
    return None


def extract_program(nca, ticket, basenca, output, keys, env):
    command = ["nstool", "-k", keys]
    if basenca:
        command += ["--basenca", basenca]
    if ticket:
        command += ["--tik", ticket]

    exefs = output / "exefs"
    romfs = output / "romfs"
    exefs.mkdir(parents=True, exist_ok=True)
    romfs.mkdir(parents=True, exist_ok=True)
    run([*command, "-x", "/0", exefs, nca], env=env)
    run([*command, "-x", "/1", romfs, nca], env=env)

    for module in ("main", "sdk", "subsdk0", "subsdk1", "subsdk2", "subsdk3", "subsdk4"):
        if not (exefs / module).is_file():
            raise RuntimeError(f"nstool did not extract ExeFS/{module}")
    if not any(romfs.iterdir()):
        raise RuntimeError("nstool did not extract RomFS")

    build_id = (exefs / "main").read_bytes()[0x40:0x54].hex().upper()
    if build_id not in KNOWN_MAIN_BUILD_IDS:
        raise RuntimeError(
            f"unexpected main build ID {build_id}; expected one of {', '.join(sorted(KNOWN_MAIN_BUILD_IDS))}"
        )
    return build_id


def extract_dlc(dlc_path, work, output, keys, title_keys, nstool_env, title_file):
    nsp = decompress(dlc_path, work / "dlc", keys, title_keys)
    ncas, tickets = unpack(nsp, work / "dlc-nca", keys, nstool_env)
    add_ticket_keys(tickets, keys, nstool_env, title_file)
    pub = find_nca(ncas, tickets, keys, nstool_env, "publicdata")
    if pub is None:
        raise RuntimeError(f"DLC package {dlc_path} has no PublicData NCA")

    prog_id = int(pub["prog_id"], 16)
    base_id = prog_id & ~0xFFF
    index = prog_id & 0xFFF
    if index <= 0:
        raise RuntimeError(f"unexpected AOC index {index} for ProgID {prog_id:#018x}")

    aoc_dir = output / "aoc" / str(index)
    aoc_dir.mkdir(parents=True, exist_ok=True)
    command = ["nstool", "-k", keys]
    if pub["ticket"]:
        command += ["--tik", pub["ticket"]]
    run([*command, "-x", "/0", aoc_dir, pub["path"]], env=nstool_env)
    if not any(aoc_dir.iterdir()):
        raise RuntimeError(f"nstool did not extract PublicData for AOC index {index}")

    return {"base_id": f"0x{base_id:016x}", "index": index, "prog_id": f"0x{prog_id:016x}"}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", required=True, type=Path)
    parser.add_argument("--update", type=Path)
    parser.add_argument("--dlc", action="append", default=[], type=Path)
    parser.add_argument("--keys", required=True, type=Path)
    parser.add_argument("--title-keys", type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()

    keys = args.keys.resolve()
    for source in (args.base, keys):
        if not source.is_file():
            raise RuntimeError(f"missing input: {source}")

    title_keys = args.title_keys.resolve() if args.title_keys else None
    if title_keys is not None and not title_keys.is_file():
        raise RuntimeError(f"missing input: {title_keys}")

    work = args.out / "_dump-work"
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True)
    nstool_env, title_file = prepare_nstool_home(work, title_keys)

    base = decompress(args.base.resolve(), work / "base", keys, title_keys)
    base_ncas, base_tickets = unpack(base, work / "base-nca", keys, nstool_env)
    add_ticket_keys(base_tickets, keys, nstool_env, title_file)
    base_prog = find_nca(base_ncas, base_tickets, keys, nstool_env, "program")
    if base_prog is None:
        raise RuntimeError("base package has no Program NCA")

    if args.update is not None:
        if not args.update.is_file():
            raise RuntimeError(f"missing update input: {args.update}")
        upd = decompress(args.update.resolve(), work / "update", keys, title_keys)
        upd_ncas, upd_tickets = unpack(upd, work / "update-nca", keys, nstool_env)
        add_ticket_keys(upd_tickets, keys, nstool_env, title_file)
        upd_prog = find_nca(upd_ncas, upd_tickets, keys, nstool_env, "program")
        if upd_prog is None:
            raise RuntimeError("update package has no Program NCA")
        build_id = extract_program(
            upd_prog["path"],
            upd_prog["ticket"],
            base_prog["path"],
            args.out,
            keys,
            nstool_env,
        )
        program_id = upd_prog["prog_id"]
    else:
        build_id = extract_program(
            base_prog["path"],
            base_prog["ticket"],
            None,
            args.out,
            keys,
            nstool_env,
        )
        program_id = base_prog["prog_id"]

    aoc_entries = []
    for idx, dlc in enumerate(args.dlc):
        if not dlc.is_file():
            raise RuntimeError(f"missing DLC input: {dlc}")
        aoc_entries.append(
            extract_dlc(
                dlc.resolve(),
                work / f"dlc-{idx}",
                args.out,
                keys,
                title_keys,
                nstool_env,
                title_file,
            )
        )

    meta = {
        "program_id": f"0x{program_id}",
        "main_build_id": build_id,
        "version": KNOWN_MAIN_BUILD_IDS[build_id],
        "aoc": aoc_entries,
    }
    (args.out / "dump.json").write_text(json.dumps(meta, indent=2) + "\n")
    shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as error:
        sys.exit(f"error: {error}")
