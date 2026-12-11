"""Compare native Linux CLIs on the pinned projects prepared by run.mjs setup."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import random
import statistics
import subprocess
import tempfile
from time import perf_counter_ns


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--corpus", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--sasso", type=Path, required=True)
    parser.add_argument("--dart-pinned", type=Path, required=True)
    parser.add_argument("--dart-current", type=Path, required=True)
    parser.add_argument("--grass", type=Path, required=True)
    parser.add_argument("--style", choices=["expanded", "compressed"], default="expanded")
    parser.add_argument("--gnu-time", type=Path, default=Path("/usr/bin/time"))
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.rounds < 1:
        parser.error("--rounds must be positive")
    root = args.corpus.resolve()
    engines = {k: getattr(args, k).resolve() for k in ("dart_pinned", "dart_current", "grass", "sasso")}
    projects = json.loads((root / "projects.json").read_text())["projects"]
    report = {
        "versions": {k: subprocess.check_output([p, "--version"], text=True).strip() for k, p in engines.items()},
        "cpus": sorted(os.sched_getaffinity(0)), "style": args.style, "rounds": args.rounds, "projects": {},
    }
    rng = random.Random(223)
    for project in projects:
        name = project["name"]
        result = report["projects"][name] = {}
        if "skip" in project:
            result["skip"] = project["skip"]
            continue
        repo = root / "repos" / name
        sha = subprocess.check_output(["git", "-C", repo, "rev-parse", "HEAD"], text=True).strip()
        if sha != project["sha"]:
            raise ValueError(f"{name} checkout {sha} differs from manifest")
        result["sha"] = sha
        entry = project["entry"]
        entry = root / "prep" / name / entry[6:] if entry.startswith("@prep/") else repo / entry
        paths = []
        for p in project.get("loadPaths", []):
            path = {"@node_modules": root / "node_modules", "@shim": root / "prep" / (name + "-shim")}.get(p, repo / p)
            paths.extend(["-I", path])
        rows = result["engines"] = {}
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "out.css"
            rss_file = Path(tmp) / "rss"
            commands = {}
            for key, binary in engines.items():
                cmd = [binary, "--quiet", "--style=" + args.style]
                if key != "grass":  # grass emits no source map by default.
                    cmd.append("--no-source-map")
                cmd.extend([*paths, entry])
                cmd += ["-o", output] if key == "sasso" else [output]
                output.unlink(missing_ok=True)
                trial = subprocess.run(cmd, capture_output=True)
                if trial.returncode:
                    rows[key] = {"exit": trial.returncode, "error": trial.stderr.decode(errors="replace").strip()[:500]}
                    continue
                css = output.read_bytes()
                rows[key] = {"css_bytes": len(css), "sha256": hashlib.sha256(css).hexdigest(), "ms": [], "rss_kib": []}
                commands[key] = cmd
                # Each successful engine has two untimed warmups including the output check.
                subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if "dart_pinned" not in commands:
                raise RuntimeError(f"{name}: pinned Dart failed: {rows['dart_pinned']}")
            keys = list(commands)
            # Rotate the first engine each round, reshuffling at each full rotation.
            for round_no in range(args.rounds):
                if round_no % len(keys) == 0:
                    rng.shuffle(keys)
                offset = round_no % len(keys)
                for key in keys[offset:] + keys[:offset]:
                    start = perf_counter_ns()
                    subprocess.run(commands[key], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                    rows[key]["ms"].append(round((perf_counter_ns() - start) / 1e6, 3))
                    if hashlib.sha256(output.read_bytes()).hexdigest() != rows[key]["sha256"]:
                        raise RuntimeError(f"{name}/{key}: CSS changed between samples")
            # Keep the GNU time wrapper out of wall-time sampling.
            for key, cmd in commands.items():
                for _ in range(3):
                    subprocess.run([args.gnu_time, "-f", "%M", "-o", rss_file, *cmd], check=True,
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                    rows[key]["rss_kib"].append(int(rss_file.read_text()))
        print(name, {k: round(statistics.median(v["ms"]), 2) if "ms" in v else "failed"
                     for k, v in rows.items()}, flush=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()
