"""Prepare the pinned dependency-free Lila stylesheets for the batch comparison."""
import argparse
import json
from pathlib import Path
import subprocess


REVISION = "87d8fbeb7c93dff291e8a9061e511a7cbc1422c1"


def generate_color_wrapper(root):
    # Same inputs and transformation as buildColorWrap() in ui/.build/src/sass.ts at REVISION.
    theme = root / "ui/lib/css/theme"
    variables = set()
    for file in theme.glob("_*.scss"):
        if "theme." in file.name:
            for line in file.read_text().splitlines():
                if "--c-" in line and not (0 <= line.find("//") < line.find(":")):
                    variables.add(line.split(":")[0].strip().replace("--", "", 1))
    wrap = theme / "gen/_wrap.scss"
    wrap.parent.mkdir(exist_ok=True)
    wrap.write_text("".join(f"${v}: var(--{v});\n" for v in sorted(variables)))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path, help="scratch directory containing the clean Lila checkout lila/")
    parser.add_argument("dart", type=Path, help="pinned Dart Sass CLI")
    args = parser.parse_args()
    root = args.work.resolve() / "lila"
    assert subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip() == REVISION
    generate_color_wrapper(root)
    paths = sorted(p for p in (root / "ui").rglob("*.scss") if p.parent.name == "build")
    assert len(paths) == 148
    successes = []
    failures = []
    for file in paths:
        name = str(file.relative_to(root))
        cmd = [args.dart.resolve(), "--style=compressed", "--no-source-map", "--quiet", "--no-color",
               "--no-error-css", name]
        run = subprocess.run(cmd, cwd=root, capture_output=True)
        if run.returncode:
            failures.append(name)
        else:
            successes.append(name)
    assert len(successes) == 138, failures
    (args.work / "lila-success.txt").write_text("\n".join(successes) + "\n")
    print(json.dumps(dict(successes=len(successes), failures=failures), indent=2))
