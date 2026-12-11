"""Time 40 expanded CSS writes with different sasso worker counts on Linux."""

import argparse
from hashlib import sha256
import json
from pathlib import Path
import random
import subprocess
from tempfile import TemporaryDirectory
from time import perf_counter_ns


def fingerprint(directory):
    return {p.name: sha256(p.read_bytes()).hexdigest() for p in directory.iterdir()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--batch", type=Path, required=True)
    parser.add_argument("--sasso", type=Path, required=True)
    parser.add_argument("--dart", type=Path, required=True)
    parser.add_argument("--gnu-time", type=Path, default=Path("/usr/bin/time"))
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    files = sorted(args.batch.glob("*.scss"))
    if len(files) != 40:
        parser.error("--batch must contain the 40 generated SCSS entries")
    workers = [1, 2, 4, 8, 16]
    runs = {n: {"ms": [], "rss_kib": []} for n in workers}
    rng = random.Random(223)
    with TemporaryDirectory() as scratch:
        root = Path(scratch)
        reference = None
        for sample in range(-3, 15):
            if sample % len(workers) == 0:
                rng.shuffle(workers)
            i = sample % len(workers)
            order = workers[i:] + workers[:i]
            if reference is None:
                order = [0, *order]
            for n in order:
                with TemporaryDirectory(dir=root) as out:
                    dest = Path(out)
                    cmd = [args.sasso, "--jobs", str(n)] if n else [args.dart]
                    cmd.extend(["--quiet", "--no-source-map", "--style=expanded"])
                    cmd.extend(f"{f}:{dest / f.with_suffix('.css').name}" for f in files)
                    if sample >= 12:
                        cmd = [args.gnu_time, "-o", root / "rss", "-f", "%M", *cmd]
                    start = perf_counter_ns()
                    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                    ms = (perf_counter_ns() - start) / 1e6
                    hashes = fingerprint(dest)
                    if not n:
                        assert len(hashes) == len(files)
                        reference = hashes
                    elif hashes != reference:
                        raise RuntimeError(f"CSS mismatch with {n} workers")
                    elif sample >= 12:
                        runs[n]["rss_kib"].append(int((root / "rss").read_text()))
                    elif sample >= 0:
                        runs[n]["ms"].append(round(ms, 3))
    args.output.write_text(json.dumps(runs, indent=2) + "\n")


if __name__ == "__main__":
    main()
