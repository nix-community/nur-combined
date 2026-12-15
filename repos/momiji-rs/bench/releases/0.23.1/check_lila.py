"""Compare Lila entries and embedded-source maps using the same output path."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def compile_entry(program, cwd, entry, style, output):
    with_map = style == "expanded"
    cmd = [program, "--quiet", "--no-error-css", "--style=" + style,
           "--embed-sources" if with_map else "--no-source-map", entry, output]
    result = subprocess.run(cmd, cwd=cwd, capture_output=True)
    if result.returncode:
        return None
    css = output.read_bytes()
    output.unlink()
    if not with_map:
        return css, None
    path = output.with_suffix(".css.map")
    source_map = path.read_bytes()
    path.unlink()
    return css, source_map


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path, help="directory prepared by prepare_lila.py")
    parser.add_argument("binary", type=Path)
    parser.add_argument("dart", type=Path)
    args = parser.parse_args()
    root = args.work.resolve() / "lila"
    accepted = set((args.work / "lila-success.txt").read_text().splitlines())
    paths = sorted(p for p in (root / "ui").rglob("*.scss") if p.parent.name == "build")
    assert len(paths) == 148 and len(accepted) == 138
    report = {}
    for style in ("expanded", "compressed"):
        differences, maps, failures = [], [], []
        for path in paths:
            entry = str(path.relative_to(root))
            with tempfile.TemporaryDirectory() as temp:
                output = Path(temp) / "out.css"
                dart = compile_entry(args.dart.resolve(), root, entry, style, output)
                sasso = compile_entry(args.binary.resolve(), root, entry, style, output)
                assert (dart is not None) == (sasso is not None) == (entry in accepted), entry
                if dart is None:
                    failures.append(entry)
                    continue
                if sasso[0] != dart[0]:
                    differences.append(entry)
                if sasso[1] != dart[1]:
                    maps.append(entry)
        report[style] = dict(accepted=len(accepted), failed=failures, css_differences=differences)
        if style == "expanded":
            report[style]["map_differences"] = maps
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
