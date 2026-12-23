#!/usr/bin/env python3
"""Pre-install every lazy_tools entry so generated modot shims work offline."""

import json
import os
import subprocess
import time
from pathlib import Path


def ensure_tool(name: str, spec: str, binary: str) -> str | None:
    """Ensure a tool binary is installed; return the failure reason or None."""
    last_error = ""
    for attempt in range(1, 4):
        result = subprocess.run(
            ["modot", "tool", "which", spec, binary],
            capture_output=True,
            text=True,
        )
        if result.returncode == 0:
            return None
        last_error = (result.stderr or result.stdout).strip()
        if "no artifact for current platform" in last_error:
            break
        if attempt < 3:
            time.sleep(2)
    print(f"warn: skipping {name} ({binary}, {spec}): {last_error}")
    return last_error


def main() -> None:
    dotfiles = Path(os.environ.get("DOTFILES", Path.home() / ".dotfiles"))
    config = json.loads(
        subprocess.check_output(["modot", "home", "config", "dump"], text=True)
    )
    lock = json.loads((dotfiles / "modot.lock.json").read_text())
    deps = [d for d in lock.get("dependencies", []) if d.get("kind") == "tool"]

    failed: list[str] = []
    for name, tool in sorted((config.get("lazy_tools") or {}).items()):
        ref = tool.get("ref") or tool.get("pkg") or name
        norm_ref = ref if ":" in ref else f"registry:{ref}"
        bins = tool.get("bins") or (
            [tool["alias"]]
            if tool.get("alias")
            else [norm_ref.split(":", 1)[1].split("/")[-1]]
        )
        match = next(
            (
                d
                for d in deps
                if d.get("ref") in (ref, norm_ref)
                or d.get("depName") in (ref, name)
            ),
            None,
        )
        if match is not None:
            version = match.get("currentValue") or match.get("currentVersion")
            spec = f"{match['ref']}@{version}"
        else:
            spec = norm_ref

        for binary in bins:
            print(f"prewarm {name} -> {binary} ({spec})", flush=True)
            error = ensure_tool(name, spec, binary)
            if error is not None:
                failed.append(f"{name}:{binary}")

    if failed:
        print(
            f"prewarm: {len(failed)} binary(ies) unavailable on this platform: "
            + ", ".join(failed)
        )


if __name__ == "__main__":
    main()
