"""Update the source and its matching NVIDIA redistributable archive pins."""

import argparse
import ast
import base64
import json
from pathlib import Path
import subprocess


def cuda_pins(source):
    spec = ast.parse((source / "sm86/spec/spec.py").read_text())
    for statement in spec.body:
        if isinstance(statement, ast.Assign) and any(
            isinstance(target, ast.Name) and target.id == "PINS"
            for target in statement.targets
        ):
            pins = ast.literal_eval(statement.value)
            break
    else:
        raise ValueError("PINS assignment missing from upstream sm86/spec/spec.py")

    return {
        host: {
            path.split("/", 1)[0]: {
                "path": path,
                "hash": "sha256-" + base64.b64encode(bytes.fromhex(digest)).decode(),
            }
            for path, digest in pins[host].values()
        }
        for host in ("linux", "linux-aarch64")
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", default="stable", help="nix-update version selector")
    args = parser.parse_args()
    package = Path("by-name/mk/mkw-recomp/package.nix")
    original = package.read_bytes()
    try:
        subprocess.run(
            ["nix-update", "--flake", "--src-only", "mkw-recomp", "--version", args.version],
            check=True,
        )
        source = Path(
            subprocess.check_output(
                ["nix", "build", ".#mkw-recomp.src", "--no-link", "--print-out-paths"],
                text=True,
            ).strip()
        )
        pins = json.dumps(cuda_pins(source), indent=2, sort_keys=True) + "\n"
        package.with_name("cuda-pins.json").write_text(pins)
    except (Exception, KeyboardInterrupt):
        package.write_bytes(original)
        raise


if __name__ == "__main__":
    main()
