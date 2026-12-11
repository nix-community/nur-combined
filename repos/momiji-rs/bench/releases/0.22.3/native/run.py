#!/usr/bin/env python3
"""Repeat the Linux CLI measurements in a working directory prepared by prepare.sh."""
import argparse
import csv
import hashlib
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("workdir", type=Path)
parser.add_argument("--cpu", type=int, default=4)
parser.add_argument("--runs", type=int, default=15)
parser.add_argument("--warmups", type=int, default=3)
parser.add_argument("--loops", type=int, default=32)
args = parser.parse_args()
if args.runs < 2 or args.warmups < 0 or args.loops < 1:
    parser.error("use at least two runs, zero or more warmups and one or more loop iterations")
workdir = args.workdir.resolve()
os.sched_setaffinity(0, {args.cpu})
env = dict(os.environ, NO_COLOR="1", npm_config_offline="true", npm_config_update_notifier="false")
oracle = workdir / "oracle"
grass = workdir / "grass-harness/target/release/grass-readme-bench"
npx = shutil.which("npx")
if not npx:
    raise SystemExit("npx is required")
cli = {
    "sasso": [workdir / "sasso-x86_64-unknown-linux-gnu/sasso"],
    "grass": [workdir / "grass-install/bin/grass"],
    "dart-native": [workdir / "dart-sass/sass"],
    "sass-js": [oracle / "node_modules/.bin/sass"],
    "npx-sass": [npx, "--offline", "sass"],
    "dart-native-1.109.0": [workdir / "latest/dart-sass/sass"],
}
expected_versions = {
    "sasso": "sasso 0.22.3", "grass": "grass 0.13.4", "dart-native": "1.104.1",
    "sass-js": "1.104.1", "npx-sass": "1.104.1", "dart-native-1.109.0": "1.109.0",
}
for engine, program in cli.items():
    expected_version = expected_versions[engine]
    version = subprocess.check_output([*program, "--version"], cwd=oracle, env=env, text=True).strip()
    if version != expected_version and not version.startswith(expected_version + " "):
        raise RuntimeError(f"Unexpected {engine} version: {version}")

tiny = workdir / "tiny.scss"
tiny.write_text(".a{b:c}\n")
corpus = workdir / "corpus"
large = corpus / "generated/large.scss"
entries = sorted((corpus / "batch").glob("*.scss"))
assert len(entries) == 40
single = {"startup": tiny, "cold-large": large, "cold-handwritten": corpus / "handwritten/main.scss"}
axes = [*single, "batch", "warm-large"]
engines = list(cli)


def command(engine, axis, output):
    if axis == "warm-large":
        if engine == "grass":
            return [grass, "--loop", str(args.loops), large]
        return [*cli["sasso"], "--quiet", "--no-css", "--no-source-map", "--loop", str(args.loops), large]
    if engine == "grass":
        if axis == "batch":
            return [grass, "--batch", output, *entries]
        return [*cli[engine], "--quiet", single[axis]]
    flags = [*cli[engine], "--quiet", "--no-source-map"]
    if axis != "batch":
        return [*flags, single[axis]]
    if engine == "sasso":
        flags.extend(["--jobs", "1"])
    return [*flags, *(f"{f}:{output / f.with_suffix('.css').name}" for f in entries)]


def fingerprint(outputs):
    digest = hashlib.sha256()
    total = 0
    for name, data in sorted(outputs.items()):
        digest.update(name.encode() + b"\x00" + str(len(data)).encode() + b"\x00" + data)
        total += len(data)
    return {"files": len(outputs), "bytes": total, "framed_sha256": digest.hexdigest()}


def read_batch(output):
    expected_names = {entry.with_suffix(".css").name for entry in entries}
    assert {p.name for p in output.iterdir()} == expected_names
    return {name: (output / name).read_bytes() for name in expected_names}


expected = {}
for axis in axes[:-1]:
    expected[axis] = {}
    for engine in engines:
        with tempfile.TemporaryDirectory(dir=workdir) as temp:
            output = Path(temp)
            run = subprocess.run(command(engine, axis, output), cwd=oracle, env=env, capture_output=True, check=True)
            files = read_batch(output) if axis == "batch" else {"output.css": run.stdout}
            expected[axis][engine] = fingerprint(files)
            if engine == "grass" and axis in single:
                adapter = subprocess.check_output([grass, "--stdout", single[axis]], cwd=oracle, env=env)
                assert adapter == run.stdout
    for engine in engines:
        if engine != "grass":
            assert expected[axis][engine] == expected[axis]["dart-native"]
(workdir / "native-outputs.json").write_text(json.dumps(expected, indent=2) + "\n")

with (workdir / "native-samples.csv").open("w", newline="") as sample_file:
    writer = csv.writer(sample_file, lineterminator="\n")
    writer.writerow(["round", "axis", "engine", "ms", "process_ms"])
    for idx in range(-args.warmups, args.runs):
        for i in range(len(axes)):
            axis = axes[(i + idx) % len(axes)]
            arms = engines[:2] if axis == "warm-large" else engines
            for j in range(len(arms)):
                engine = arms[(j + idx) % len(arms)]
                with tempfile.TemporaryDirectory(dir=workdir) as temp:
                    output = Path(temp)
                    argv = command(engine, axis, output)
                    start = time.perf_counter_ns()
                    run = subprocess.run(argv, cwd=oracle, env=env, stdout=subprocess.DEVNULL,
                                         stderr=subprocess.PIPE, check=True)
                    elapsed = (time.perf_counter_ns() - start) / 1e6
                    ms = elapsed
                    if axis == "warm-large":
                        ms = float(re.search(rb"([0-9.]+) ms/compile", run.stderr).group(1))
                    writer.writerow([idx, axis, engine, ms, elapsed])
                    if axis == "batch":
                        assert fingerprint(read_batch(output)) == expected[axis][engine]
        start = time.perf_counter_ns()
        subprocess.run(["/usr/bin/true"], cwd=oracle, env=env, stdout=subprocess.DEVNULL,
                       stderr=subprocess.PIPE, check=True)
        elapsed = (time.perf_counter_ns() - start) / 1e6
        writer.writerow([idx, "spawn-floor", "true", elapsed, elapsed])
        sample_file.flush()
        print(f"completed round {idx}", flush=True)
