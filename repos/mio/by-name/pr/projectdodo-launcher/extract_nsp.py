#!/usr/bin/env python3
"""Best-effort local NSP extraction glue for Project Dodo; all game data stays in user state.

NSPs of games and their updates are read with nstool (LibHac), not hactool: the
Program NCA of an update is usually a delta (BKTR) over the base game's, and the
key its ticket holds has to be decrypted to read it. nstool does both with the
console keys alone (no title.keys and no console to dump them from).
"""

import argparse
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ACNH_BASE_TITLE_ID = 0x01006F8002326000
# ACNH's application and patch title IDs differ by the Switch update offset 0x800.
TITLE_ID_UPDATE_OFFSET = 0x800


def run(command):
    result = subprocess.run(command, text=True, capture_output=True)
    if result.returncode:
        detail = (result.stderr or result.stdout).strip().splitlines()
        raise RuntimeError(detail[-1] if detail else f"command failed: {command[0]}")
    return result.stdout


def probe(nstool, keyset, nca, ticket=None, base=None):
    """The NCA's program id, content type and rights id; nstool prints these from its header."""
    command = [nstool, "-k", keyset]
    if ticket:
        command += ["--tik", ticket]
    if base:
        command += ["--basenca", base]
    result = subprocess.run([*command, nca], text=True, capture_output=True)
    text = result.stdout + result.stderr
    program = re.search(r"ProgID:\s+(0x[0-9a-fA-F]+)", text)
    kind = re.search(r"Content Type:\s+(\w+)", text)
    rights = re.search(r"RightsId:\s+([0-9A-Fa-f]{32})", text)
    return (
        int(program.group(1), 16) if program else None,
        kind.group(1).lower() if kind else "",
        rights.group(1).lower() if rights else "",
    )


def unpack(nstool, keyset, nsp, destination):
    destination.mkdir(parents=True, exist_ok=True)
    run([nstool, "-k", keyset, "-t", "pfs0", "-x", str(destination), str(nsp)])
    return sorted(destination.glob("*.nca")), sorted(destination.glob("*.tik"))


def program_nca(nstool, keyset, ncas, tickets):
    """ACNH's Program NCA, read with the ticket that matches it when it has one.

    An update's Program NCA keeps the application's program id; only its rights
    id names the update (application | 0x800), so both are compared with the
    update offset masked out.
    """
    for nca in ncas:
        ids, kind, rights = None, "", ""
        for ticket in [None, *tickets]:
            ids, kind, rights = probe(nstool, keyset, nca, ticket)
            if kind == "program":
                break
        if kind != "program":
            continue
        named = [value for value in (ids, int(rights[:16], 16) if rights else None) if value is not None]
        if any(value & ~TITLE_ID_UPDATE_OFFSET == ACNH_BASE_TITLE_ID for value in named):
            ticket = next((t for t in tickets if t.name.lower().startswith(rights)), None) if rights else None
            return nca, (str(ticket) if ticket else None)
    return None, None


def extract(nstool, keyset, nca, ticket, base, out):
    command = [nstool, "-k", keyset]
    if ticket:
        command += ["--tik", ticket]
    if base:
        command += ["--basenca", base]
    run([*command, "-x", "/0", str(out / "exefs"), str(nca)])
    run([*command, "-x", "/1", str(out / "romfs"), str(nca)])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", required=True, type=Path)
    parser.add_argument("--update", type=Path)
    parser.add_argument("--keys", required=True, type=Path, help="prod.keys file or a directory containing it")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--nstool", default="nstool")
    args = parser.parse_args()

    keyset = args.keys / "prod.keys" if args.keys.is_dir() else args.keys
    if not args.base.is_file() or not keyset.is_file():
        raise RuntimeError("The base NSP and prod.keys must both be readable files.")
    if args.update and not args.update.is_file():
        raise RuntimeError("The update NSP must be a readable file.")

    stamp = args.out / ".projectdodo-inputs"
    signature = "\n".join(
        f"{p.resolve()}:{p.stat().st_size}:{p.stat().st_mtime_ns}"
        for p in (args.base, args.update, keyset)
        if p is not None and p.exists()
    )
    if (args.out / "exefs" / "main").is_file() and (args.out / "romfs").is_dir() and stamp.is_file() and stamp.read_text() == signature:
        print(args.out)
        return

    shutil.rmtree(args.out, ignore_errors=True)
    (args.out / "exefs").mkdir(parents=True)
    (args.out / "romfs").mkdir(parents=True)

    with tempfile.TemporaryDirectory(prefix="projectdodo-nsp-") as temporary:
        work = Path(temporary)
        base_ncas, base_tickets = unpack(args.nstool, keyset, args.base, work / "base")
        base_nca, base_ticket = program_nca(args.nstool, keyset, base_ncas, base_tickets)
        if base_nca is None:
            raise RuntimeError(
                f"The base NSP does not contain Animal Crossing: New Horizons (title ID {ACNH_BASE_TITLE_ID:016x});"
                " check that prod.keys matches this dump."
            )

        if args.update:
            update_ncas, update_tickets = unpack(args.nstool, keyset, args.update, work / "update")
            update_nca, update_ticket = program_nca(args.nstool, keyset, update_ncas, update_tickets)
            if update_nca is None:
                raise RuntimeError(
                    "The update NSP has no Program NCA for Animal Crossing: New Horizons"
                    f" (title ID {ACNH_BASE_TITLE_ID + TITLE_ID_UPDATE_OFFSET:016x}); check that prod.keys matches this dump."
                )
            # The update's NCA is a delta over the base game's: nstool applies it
            # to that one, so the folders extracted are the whole game as updated.
            extract(args.nstool, keyset, update_nca, update_ticket, base_nca, args.out)
        else:
            extract(args.nstool, keyset, base_nca, base_ticket, None, args.out)

    if not (args.out / "exefs" / "main").is_file() or not any((args.out / "romfs").iterdir()):
        raise RuntimeError("nstool finished, but did not produce the exefs/main and romfs layout Project Dodo expects.")
    stamp.write_text(signature)
    print(args.out)


if __name__ == "__main__":
    sys.exit(main())
