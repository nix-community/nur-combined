import json
import os
import re
import subprocess
import sys
import tomllib
from pathlib import Path

FOLDER = Path(__file__).resolve().parent
ROOT = FOLDER.parents[1]

NAMES = {"fastapi", "fastapi-redis-sdk", "fastmcp", "fastmcp-slim", "mcp", "mcp-types"}


def run(command: list[str], capture: bool = False) -> str:
    result = subprocess.run(command, cwd=ROOT, check=True, text=True, stdout=subprocess.PIPE if capture else None)
    return result.stdout.strip() if capture else ""


def dependency_manifest(content: str) -> dict[str, dict[str, str]]:
    result: dict[str, dict[str, str]] = {}
    for package in tomllib.loads(content)["package"]:
        name = str(package["name"])
        if name not in NAMES:
            continue
        if name in result:
            raise ValueError("Multiple locked versions for " + name)
        wheels = [w for w in package.get("wheels", []) if str(w["url"]).endswith("-py3-none-any.whl")]
        if len(wheels) != 1:
            raise ValueError("Expected one portable wheel for " + name)
        url, digest = str(wheels[0]["url"]), str(wheels[0]["hash"])
        if not url.startswith("https://files.pythonhosted.org/packages/"):
            raise ValueError("Unexpected wheel host for " + name)
        if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
            raise ValueError("Invalid wheel checksum for " + name)
        result[name] = {"version": str(package["version"]), "url": url, "hash": digest.removeprefix("sha256:")}
    if result.keys() != NAMES:
        raise ValueError("Missing locked dependencies: " + str(NAMES - result.keys()))
    if result["fastmcp"]["version"] != result["fastmcp-slim"]["version"]:
        raise ValueError("FastMCP packages must have matching versions")
    if result["mcp"]["version"] != result["mcp-types"]["version"]:
        raise ValueError("MCP packages must have matching versions")
    return dict(sorted(result.items()))


def main() -> None:
    detecting = os.environ.get("NUR_DETECT_VERSION") == "1"
    target = os.environ.get("NUR_TARGET_VERSION")
    run(
        [
            "nix-update",
            "-f",
            ".",
            "basic-memory",
            "--use-github-releases",
            "--github-releases-limit",
            "100",
            *([f"--version={target}"] if target else []),
            *sys.argv[1:],
            *(["--no-src", "--src-only"] if detecting else []),
        ],
    )
    if not detecting:
        src = run(["nix-build", "-A", "basic-memory.src", "--no-out-link"], capture=True)
        manifest = dependency_manifest((Path(src) / "uv.lock").read_text())
        (FOLDER / "dependencies.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()
