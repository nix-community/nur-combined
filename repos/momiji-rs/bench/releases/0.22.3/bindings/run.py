"""Collect Node API, CLI, or watch samples from a scratch npm installation."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import random
import shutil
import subprocess
import tempfile
import time


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def api_samples(work, node):
    with tempfile.TemporaryDirectory(dir=work) as temp:
        driver = Path(temp) / "api.mjs"
        shutil.copyfile(Path(__file__).with_name("api.mjs"), driver)
        yield from measure_api_calls(work, node, driver)


def measure_api_calls(work, node, driver):
    source = Path(__file__).resolve().parents[4] / "bench/corpus/generated/large.scss"
    engines = [f"{name}/{call}" for name in ("native", "size", "speed", "dart", "embedded", "compiler")
               for call in ("sync", "async")]
    for mode, count in (("fresh", 5), ("steady", 3)):
        for block in range(count):
            order = engines.copy()
            seed = 4112 + block * 37 if mode == "fresh" else 5563 + block
            random.Random(seed).shuffle(order)
            for engine in order:
                start = time.perf_counter()
                run = subprocess.run([node, driver, engine, mode, source], cwd=work, check=True,
                                     text=True, capture_output=True)
                elapsed = (time.perf_counter() - start) * 1000
                result = json.loads(run.stdout)
                assert result["hashes"] == ["645d0c3f49df772259742425155f9b35742adf274aafe680e7f46056a6ec3346"]
                yield dict(engine=engine, block=block, mode=mode, wall_ms=elapsed, **result)


def cli_arms(work, node, binary, dart, jobs):
    js = [node, work / "node_modules/sasso/cli.mjs"]
    yield "dart", [dart], {}
    for j in jobs:
        flags = ["-j", str(j)]
        yield f"binary/{j}", [binary, *flags], {}
        for engine in ("native", "wasm"):
            yield f"{engine}/{j}", [*js, *flags], {"SASSO_BINARY": "0", "SASSO_ENGINE": engine}
        yield f"matched/{j}", [*js, *flags], {"PATH": str(binary.parent) + os.pathsep + os.environ["PATH"]}


def cli_samples(case, work, node, binary, dart):
    repo = Path(__file__).resolve().parents[4]
    cwd = repo if case == "batch" else work / "lila"
    if case == "batch":
        entries = sorted((repo / "bench/corpus/batch").glob("*.scss"))
    else:
        entries = (work / "lila-success.txt").read_text().splitlines()
        if case == "one":
            entries = entries[:1]
    options = ["--quiet", "--no-color", "--no-error-css", "--stop-on-error", "--quiet-deps"]
    options += ["--embed-sources"] if case == "one" else ["--style=compressed", "--no-source-map"]
    arms = list(cli_arms(work, node, binary, dart, [1] if case == "one" else [1, 4]))
    base_env = {k: v for k, v in os.environ.items() if k not in {"SASSO_BINARY", "SASSO_ENGINE"}}
    digests = {}
    for block in range(6):
        order = arms.copy()
        random.Random(91089 + block).shuffle(order)
        for arm, cmd, env in order:
            with tempfile.TemporaryDirectory() as td:
                out = Path(td)
                pairs = [f"{entry}:{out / (str(i) + '.css')}" for i, entry in enumerate(entries)]
                start = time.perf_counter()
                subprocess.run([*cmd, *options, *pairs], cwd=cwd, env={**base_env, **env}, check=True,
                               stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
                elapsed = (time.perf_counter() - start) * 1000
                files = {p.name: sha256(p.read_bytes()) for p in out.iterdir()}
                assert len(files) == len(entries) * (2 if case == "one" else 1)
                assert digests.setdefault(arm, files) == files
                yield dict(arm=arm, block=block, ms=elapsed)
    ref = digests["binary/1"]
    for arm, files in digests.items():
        diff = [name for name, digest in files.items() if ref[name] != digest]
        assert not diff or arm == "dart"
        yield dict(arm=arm, files=len(files), differences_vs_sasso=diff)


def wait_for(proc, predicate, timeout):
    deadline = time.monotonic() + timeout
    while proc.poll() is None and time.monotonic() < deadline:
        if predicate():
            return True
        time.sleep(.001)
    return False


def watch_samples(work, node, binary, dart):
    arms = [("js", [node, work / "node_modules/sasso/cli.mjs"]), ("binary", [binary]),
            ("dart", [dart]), ("dart-poll", [dart, "--poll"])]
    phases = [.55 + (i + .5) / 12 for i in range(12)]
    random.Random(121110).shuffle(phases)
    for block, phase in enumerate(phases):
        order = arms.copy()
        random.Random(9127 + block).shuffle(order)
        for arm, cmd in order:
            with tempfile.TemporaryDirectory() as td:
                root = Path(td)
                (root / "a.scss").write_text('@use "dep"; .x { color: dep.$c; }')
                dep = root / "_dep.scss"
                dep.write_text("$c: #123456;")
                css = root / "css.css"
                log = root / "watch.log"
                env = {**os.environ, "SASSO_ENGINE": "native", "SASSO_BINARY": "0"}
                with log.open("wb") as output:
                    p = subprocess.Popen([*cmd, "--no-source-map", "--watch", "a.scss:css.css"],
                                         cwd=root, env=env, stdout=output, stderr=subprocess.STDOUT)
                    try:
                        def ready():
                            return (css.is_file() and css.read_text() == ".x {\n  color: #123456;\n}\n"
                                    and "is watching" in log.read_text())
                        assert wait_for(p, ready, 12), log.read_text()
                        time.sleep(phase)
                        swap = root / ".dep.swp"
                        swap.write_text("$c: #654321;")
                        start = time.perf_counter()
                        os.replace(swap, dep)
                        ok = wait_for(p, lambda: css.exists() and css.read_text() == ".x {\n  color: #654321;\n}\n", 20)
                        elapsed = (time.perf_counter() - start) * 1000
                        yield dict(arm=arm, block=block, ms=elapsed if ok else None, settle_s=phase)
                    finally:
                        p.terminate()
                        try:
                            p.wait(2)
                        except subprocess.TimeoutExpired:
                            p.kill()
                            p.wait()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", choices=["api", "batch", "lila", "one", "watch"])
    parser.add_argument("--work", type=Path, required=True, help="scratch directory containing node_modules")
    parser.add_argument("--binary", type=Path, help="release binary named sasso")
    parser.add_argument("--dart", type=Path, help="Dart Sass 1.104.1 standalone launcher")
    args = parser.parse_args()
    work = args.work.resolve()
    node = shutil.which("node")
    if args.case == "api":
        samples = api_samples(work, node)
    else:
        if not args.binary or not args.dart:
            parser.error("--binary and --dart are required for CLI and watch samples")
        if args.case == "watch":
            samples = watch_samples(work, node, args.binary.resolve(), args.dart.resolve())
        else:
            samples = cli_samples(args.case, work, node, args.binary.resolve(), args.dart.resolve())
    for sample in samples:
        print(json.dumps(sample), flush=True)
