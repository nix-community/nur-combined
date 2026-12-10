# pyright: reportAny=false, reportUnusedCallResult=false, reportUnusedExpression=false, reportUnknownLambdaType=false, reportUnknownArgumentType=false, reportUnknownMemberType=false, reportUnknownVariableType=false
import hashlib
import json
import os
import sys
from functools import reduce
from pathlib import Path

FOLDER = Path(__file__).resolve().parent
ROOT = FOLDER.parents[1]
sys.path.insert(0, str(ROOT))
from tools import maintain
from tools.maintain import Pipe


def run(command: list[str], capture: bool = False) -> str:
    return maintain.run(ROOT, command, capture=capture)


def run_json(command: list[str]):
    return json.loads(run(command, capture=True))


def refresh() -> None:
    version = run(["nix", "eval", "-f", ".", "fluxdown-server.version", "--raw"], True)
    checksums = (
        Pipe([
            "gh", "release", "download", f"v{version}",
            "--repo", "zerx-lab/FluxDown",
            "--pattern", "SHA256SUMS-server.txt",
            "--output", "-",
        ])
        | (lambda cmd: run(cmd, True).splitlines())
        | (lambda lines: {p[-1].lstrip("*"): p[0] for line in lines if len(p := line.split()) == 2})
    ).value

    def apply_system(content: str, system: str) -> str:
        source = run_json([
            "nix", "eval", f".#packages.{system}.fluxdown-server.src",
            "--apply", "src: { inherit (src) url outputHash; }", "--json",
        ])
        fetched = run_json(["nix", "store", "prefetch-file", "--json", source["url"]])
        filename = source["url"].rsplit("/", 1)[-1]
        if hashlib.sha256(Path(fetched["storePath"]).read_bytes()).hexdigest() != checksums.get(filename):
            raise ValueError(f"Release checksum mismatch: {filename}")
        old, new = source["outputHash"], fetched["hash"]
        if old == new:
            return content
        if content.count(old) != 1:
            raise ValueError("Cannot uniquely locate source hash")
        return content.replace(old, new)

    target = FOLDER / "default.nix"
    (
        Pipe(run_json(["nix", "eval", "-f", ".", "fluxdown-server.meta.platforms", "--json"]))
        | (lambda systems: reduce(apply_system, systems, target.read_text()))
        | target.write_text
    )
    run([sys.executable, str(FOLDER / "update-settings.py")])


def main() -> None:
    saved = {name: (FOLDER / name).read_bytes() for name in ("default.nix", "settings-schema.json")}
    target = os.environ.get("NUR_TARGET_VERSION") or (
        Pipe([
            "gh", "api", "repos/zerx-lab/FluxDown/releases?per_page=100", "--jq",
            'first(.[] | select((.draft or .prerelease | not) and any(.assets[]; .name == "SHA256SUMS-server.txt")) | .tag_name) // ""',
        ])
        | (lambda cmd: run(cmd, True).removeprefix("v"))
    ).value
    if not target:
        return
    detecting = os.environ.get("NUR_DETECT_VERSION") == "1"
    try:
        run([
            "nix-update", "-f", ".", "fluxdown-server", "--no-src", f"--version={target}",
            *sys.argv[1:], *(["--src-only"] if detecting else []),
        ])
        if not detecting:
            refresh()
    except BaseException:
        for name, content in saved.items():
            (FOLDER / name).write_bytes(content)
        raise


if __name__ == "__main__":
    main()
