#!/usr/bin/env python3
"""Extract FAST RMX 1.0.0 from an NSP/NSZ into exefs + romfs."""

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path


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

    env = dict(os.environ, HOME=str(home))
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


def probe(nca, keys, env, ticket=None):
    command = ["nstool", "-k", keys]
    if ticket:
        command += ["--tik", ticket]
    try:
        text = run([*command, nca], env=env)
    except RuntimeError:
        return None, "", ""

    kind = re.search(r"Content Type:\s+(\w+)", text)
    rights = re.search(r"RightsId:\s+([0-9A-Fa-f]{32})", text)
    return (
        kind.group(1).lower() if kind else "",
        rights.group(1).lower() if rights else "",
    )


def program_nca(ncas, tickets, keys, env):
    for nca in ncas:
        kind, rights = "", ""
        for ticket in [None, *tickets]:
            kind, rights = probe(nca, keys, env, ticket)
            if kind == "program":
                ticket = (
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
                return {"path": nca, "ticket": ticket}
    return None


def extract(nca, ticket, output, keys, env):
    command = ["nstool", "-k", keys]
    if ticket:
        command += ["--tik", ticket]

    exefs = output / "exefs"
    romfs = output / "romfs"
    exefs.mkdir(parents=True, exist_ok=True)
    romfs.mkdir(parents=True, exist_ok=True)
    run([*command, "-x", "/0", exefs, nca], env=env)
    run([*command, "-x", "/1", romfs, nca], env=env)

    for module in ("main", "sdk"):
        if not (exefs / module).is_file():
            raise RuntimeError(f"nstool did not extract ExeFS/{module}")
    if not any(romfs.iterdir()):
        raise RuntimeError("nstool did not extract RomFS")

    build_id = (exefs / "main").read_bytes()[0x40:0x54].hex().upper()
    expected = "C0F68FCCBDA04BB533C11808E1C5360700000000"
    if build_id != expected:
        raise RuntimeError(
            f"unexpected main build ID {build_id}; expected FAST RMX 1.0.0 ({expected})"
        )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", required=True, type=Path)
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
    program = program_nca(base_ncas, base_tickets, keys, nstool_env)
    if program is None:
        raise RuntimeError("base package has no Program NCA")

    extract(program["path"], program["ticket"], args.out, keys, nstool_env)
    shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as error:
        sys.exit(f"error: {error}")
