import base64
import json
import os
import subprocess
import sys
from pathlib import Path

FOLDER = Path(__file__).resolve().parent
ROOT = FOLDER.parents[1]


def run(command: list[str], capture: bool = False) -> str:
    result = subprocess.run(command, cwd=ROOT, check=True, text=True, stdout=subprocess.PIPE if capture else None)
    return result.stdout.strip() if capture else ""


def verify_checksums(version: str, systems: list[str]) -> None:
    raw = run(
        [
            "gh",
            "release",
            "download",
            f"v{version}",
            "--repo",
            "zerx-lab/FluxDown",
            "--pattern",
            "SHA256SUMS-server.txt",
            "--output",
            "-",
        ],
        capture=True,
    )
    checksums = {
        parts[-1].lstrip("*"): "sha256-" + base64.b64encode(bytes.fromhex(parts[0])).decode()
        for line in raw.splitlines()
        if len(parts := line.split()) == 2
    }
    for system in systems:
        source = json.loads(
            run(
                [
                    "nix",
                    "eval",
                    "-f",
                    ".",
                    f"fluxdown-server.src-{system}",
                    "--apply",
                    "src: { inherit (src) url outputHash; }",
                    "--json",
                ],
                capture=True,
            )
        )
        filename = source["url"].rsplit("/", 1)[-1]
        if source["outputHash"] != checksums.get(filename):
            raise ValueError(f"Release checksum mismatch: {filename}")


def main() -> None:
    target = os.environ.get("NUR_TARGET_VERSION") or run(
        [
            "gh",
            "api",
            "repos/zerx-lab/FluxDown/releases?per_page=100",
            "--jq",
            'first(.[] | select((.draft or .prerelease | not) and any(.assets[]; .name == "SHA256SUMS-server.txt")) | .tag_name) // ""',
        ],
        capture=True,
    ).removeprefix("v")
    if not target:
        return
    detecting = os.environ.get("NUR_DETECT_VERSION") == "1"
    systems: list[str] = json.loads(
        run(["nix", "eval", "-f", ".", "fluxdown-server.meta.platforms", "--json"], capture=True)
    )
    custom_deps = [arg for system in systems for arg in ("--custom-dep", f"src-{system}")]
    run(
        [
            "nix-update",
            "-f",
            ".",
            "fluxdown-server",
            "--no-src",
            f"--version={target}",
            *custom_deps,
            *sys.argv[1:],
            *(["--src-only"] if detecting else []),
        ]
    )
    if not detecting:
        verify_checksums(target, systems)
        run([sys.executable, str(FOLDER / "update-settings.py")])


if __name__ == "__main__":
    main()
