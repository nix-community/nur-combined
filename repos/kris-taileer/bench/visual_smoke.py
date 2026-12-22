import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def check(engine, bridge=None):
    cases = [
        ("visual-ocr.png", "image-ocr", b"demo{image_text_42}"),
        ("visual-morse.wav", "wave-morse", b"SOSA"),
    ]
    with tempfile.TemporaryDirectory(prefix="unpaxer-visual-smoke-") as work:
        for name, method, expected in cases:
            source = ROOT / "tests" / "fixtures" / name
            output = Path(work) / name
            subprocess.run([engine, "--stego", "-o", output, source], check=True)
            report = json.loads((output / "report.json").read_text(encoding="utf-8"))
            hits = [f for f in report["findings"] if f["format"] == method and f.get("output") is not None]
            assert hits, (method, report["findings"])
            assert any((output / report["artifacts"][f["output"]]["path"]).read_bytes() == expected for f in hits)
            assert not any(f["format"] == "visual-analysis" for f in report["findings"])
        if bridge:
            source = ROOT / "tests" / "fixtures" / cases[0][0]
            output = Path(work) / "recipe"
            subprocess.run([bridge, "unpack", "-backend", "auto", "-stego", "-engine", engine,
                            "-output", output, source], check=True, stdout=subprocess.DEVNULL)
            recipe = json.loads((output / "recipe.json").read_text(encoding="utf-8"))
            assert any(f["format"] == "image-ocr" for step in recipe["steps"] for f in step.get("layers", []))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("engine", type=Path)
    parser.add_argument("--bridge", type=Path)
    args = parser.parse_args()
    check(args.engine.resolve(), args.bridge.resolve() if args.bridge else None)
