"""Stage independently validated updates in a clean CI checkout."""

import os
from pathlib import Path
import subprocess
import sys

import update


# Keep ordinary updaters independent of optional parser dependencies.
REPAIR = {"paseo-tray": "manual-daemon.patch", "dsh-gtk": "local-session.patch",
          "cc-switch": "linux-quick-panel-toggle.patch"}


def git(*args):
    return subprocess.check_output(["git", *args], cwd=update.ROOT, text=True)


def build_targets(item):
    target = ".#" + item["attribute"]
    if item["attribute"] in REPAIR:
        return [target]
    if item["kind"] == "typora-plugin":
        return [target, *(target + ".tests." + test for test in ("layout", "runtime", "gui"))]
    if item["kind"] in ("deveco-cli", "deveco-hypium"):
        return [target + ".tests.runtime"]
    if "tagPrefix" in item or item.get("cargoLock") or item["kind"] == "ohos-sdk":
        return [target]
    return []


def run_step(command, limit, *, token=False):
    env = os.environ.copy()
    if not token:
        env.pop("GITHUB_TOKEN", None)
    # Bound the entire process group, including downloads spawned by the updater.
    return subprocess.run(
        ["timeout", "--kill-after=30s", limit, *command], cwd=update.ROOT, env=env,
    ).returncode


def update_package(item):
    name = item["attribute"]
    allowed = {item["file"]}
    if item["kind"] == "github-source" or item.get("cargoLock"):
        allowed.add(Path(item["file"]).with_name("Cargo.lock").as_posix())

    # Keep each updater in its own process. A failed download, SystemExit or
    # partially written lock file must not prevent the next rule from running.
    phase = "update"
    limit = "35m" if item["kind"] == "cc-switch" else "20m"
    code = run_step([sys.executable, "scripts/update.py", name], limit, token=True)
    changed = set(git("diff", "--no-renames", "--name-only", "-z").split("\0")) - {""}
    if not changed <= allowed or any(not path.startswith("pkgs/") for path in changed):
        raise SystemExit(f"{name}: unexpected update paths: {sorted(changed)}")
    targets = build_targets(item)
    if not code and changed and name in REPAIR:
        phase = "patch validation"
        allowed.add(f"pkgs/{name}/{REPAIR[name]}")
        python = os.environ.get("PATCH_PYTHON", sys.executable)
        code = run_step([python, "-m", "scripts.patches.runner", name], "95m")
        changed = set(git("diff", "--no-renames", "--name-only", "-z").split("\0")) - {""}
        if not changed <= allowed:
            raise SystemExit(f"{name}: unexpected patch paths: {sorted(changed)}")
    if not code and changed and targets:
        phase = "build"
        code = run_step([
            "nix", "--extra-experimental-features", "nix-command flakes",
            "build", "--fallback", "--no-link", *targets,
        ], "45m")

    if code:
        # Restore from the index, not HEAD. Another component may already
        # have staged a successful change to the same DevEco manifest.
        if changed:
            git("restore", "--worktree", "--", *sorted(changed))
        reason = "timed out" if code == 124 else f"failed (exit {code})"
        return f"{phase} {reason}"
    if not changed:
        return "unchanged"
    git("add", "--", *sorted(changed))
    return "updated"


def main():
    if git("status", "--porcelain"):
        raise SystemExit("Batch updates require a clean checkout")
    items = update.selected_updates(update.load_updates())
    updated, failed = [], []
    for item in items:
        name = item["attribute"]
        print(f"::group::{name}", flush=True)
        try:
            result = update_package(item)
        finally:
            print("::endgroup::", flush=True)
        if result == "updated":
            updated.append(name)
        elif result != "unchanged":
            failed.append(f"{name}: {result}")
            print(f"::warning::{name}: {result}, keeping previous version", flush=True)

    summary = [
        "## Package updates",
        f"{len(updated)} updated, {len(items) - len(updated) - len(failed)} unchanged, "
        f"{len(failed)} failed.",
        "",
        *(f"- Updated `{name}`" for name in updated),
        *(f"- Kept previous version — {failure}" for failure in failed),
    ]
    print("\n".join(summary))
    if path := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(path, "a", encoding="utf-8") as output:
            print("\n".join(summary), file=output)
    if failed and not updated:
        raise SystemExit("Updates failed and no changes passed validation")


if __name__ == "__main__":
    main()
