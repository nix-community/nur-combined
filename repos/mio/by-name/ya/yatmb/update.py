"""Update YATMB version/src and the nested rustTools cargoHash together."""

from __future__ import annotations

import argparse
import re
import subprocess
from pathlib import Path


PACKAGE = Path("by-name/ya/yatmb/package.nix")
CARGO_HASH_RE = re.compile(r'(cargoHash\s*=\s*")[^"]*(";)')


def run(cmd: list[str]) -> str:
    return subprocess.check_output(cmd, text=True).strip()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", default="stable", help="nix-update version selector")
    args = parser.parse_args()

    original = PACKAGE.read_bytes()
    try:
        subprocess.run(
            [
                "nix-update",
                "--flake",
                "--version",
                args.version,
                "yatmb",
            ],
            check=True,
        )

        # Force the nested vendor FOD to report the cargoHash for the new Cargo.lock.
        PACKAGE.write_text(CARGO_HASH_RE.sub(r"\1sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\2", PACKAGE.read_text(), count=1))
        build = subprocess.run(
            ["nix", "build", ".#yatmb.rustTools", "--no-link"],
            capture_output=True,
            text=True,
        )
        match = re.search(r"got:\s+(sha256-[A-Za-z0-9+/=]+)", build.stderr)
        if build.returncode == 0:
            raise SystemExit("expected cargoHash mismatch after blanking, but rustTools built")
        if not match:
            raise SystemExit(f"could not parse cargoHash from nix build:\n{build.stderr[-4000:]}")
        PACKAGE.write_text(CARGO_HASH_RE.sub(rf"\1{match.group(1)}\2", PACKAGE.read_text(), count=1))

        # Confirm the tools derivation evaluates with the refreshed hash.
        run(["nix", "build", ".#yatmb.rustTools", "--no-link"])
    except (Exception, KeyboardInterrupt):
        PACKAGE.write_bytes(original)
        raise


if __name__ == "__main__":
    main()
