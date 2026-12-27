"""Track the 2.x suite and upstream drift independently of the 1.x ratchets."""
from collections import Counter
import json
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
REPO = "https://github.com/sass/sass-spec.git"
# Last mainline change for Dart Sass 2.3.0. Keep this comparison fixed when
# upstream changes the case set. These counts are informational, never gates.
V2 = "281a59e76822af1a79883e060eeebbe56d91afdb"
V2_PASSING = 13928


def score(checkout, sha, output):
    # Mixed line endings can leave a fresh checkout dirty. This checkout
    # is private to main() and contains only disposable upstream fixtures.
    subprocess.run(["git", "-C", checkout, "checkout", "-q", "--force", "--detach", sha], check=True)
    output.unlink(missing_ok=True)
    proc = subprocess.run([
        sys.executable, HERE / "run_spec.py", "--quiet",
        "--suite", checkout / "spec", "--out", output,
        "--compiler-arg=--experimental-dart-sass-2",
    ], stdout=sys.stderr)
    # run_spec exits 1 for ordinary CSS mismatches. A missing report, empty
    # suite or harness failure must still surface in the scheduled job.
    if proc.returncode not in (0, 1):
        proc.check_returncode()
    report = json.loads(output.read_text(encoding="utf-8"))
    summary = report["summary"]
    if not summary["attempted"] or proc.returncode != int(summary["fail"] > 0):
        raise RuntimeError("inconsistent sass-spec result")
    report["spec_commit"] = sha
    output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def describe(label, report):
    s = report["summary"]
    passing = s["pass_including_error_expected"]
    print(f"## {label} (`{report['spec_commit'][:12]}`)")
    print(f"\n{passing:,} / {s['attempted']:,} passed ({s['pass_pct_of_attempted']:.2f}%). "
          f"{s['fail']:,} failed and {s['skip']:,} skipped.\n")
    if report["spec_commit"] == V2:
        print(f"Passing cases changed by {passing - V2_PASSING:+,} since the 2.3.0 reference run.\n")
    groups = Counter("/".join(c["name"].split(":")[0].split("/")[:2])
                     for c in report["cases"] if c["status"] == "FAIL")
    if groups:
        print("| Largest failing groups | Failures |\n|---|---:|")
        for group, count in groups.most_common(10):
            print(f"| `{group}` | {count} |")
        print()


def main():
    # Keep the regular checkout and both version files intact, even locally.
    with tempfile.TemporaryDirectory() as tmp:
        git = ["git", "-C", tmp]
        subprocess.run([*git, "init", "-q"], check=True)
        subprocess.run([*git, "fetch", "-q", "--depth=1", REPO, "HEAD"], check=True)
        head = subprocess.check_output([*git, "rev-parse", "FETCH_HEAD"], text=True).strip()
        if head != V2:
            subprocess.run([*git, "fetch", "-q", "--depth=1", REPO, V2], check=True)
        describe("Dart Sass 2.3.0 suite", score(Path(tmp), V2, HERE / "results-v2.json"))
        latest = HERE / "results-upstream.json"
        if head == V2:
            latest.unlink(missing_ok=True)
            print("Upstream HEAD matches the 2.3.0 snapshot.")
        else:
            describe("Upstream HEAD", score(Path(tmp), head, latest))


if __name__ == "__main__":
    main()
