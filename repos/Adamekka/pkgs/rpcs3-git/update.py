#!/usr/bin/env python3
"""Pin RPCS3 and the submodules listed in submodules.json to one upstream commit."""

import argparse
import json
import re
import subprocess
import tempfile
from pathlib import Path
from urllib.parse import urljoin

REPOSITORY_URL = "https://github.com/RPCS3/rpcs3.git"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--revision",
        default="master",
        help="RPCS3 revision to update to, default: master",
    )
    args = parser.parse_args()
    package_path = Path(__file__).with_name("default.nix")
    pins_path = Path(__file__).with_name("submodules.json")
    original_package = package_path.read_bytes()
    original_pins = pins_path.read_bytes()
    current = json.loads(original_pins)

    with tempfile.TemporaryDirectory(prefix="rpcs3-update-") as repository:

        def git(*arguments):
            # Background maintenance could still be writing when the clone is deleted.
            options = ["-C", repository, "-c", "maintenance.auto=false"]
            return subprocess.check_output(
                ["git", *options, *arguments], text=True
            ).strip()

        # The version needs the full history to find the last release, but not its files.
        # Git downloads the few trees and files read below on demand.
        git(
            "clone",
            "--quiet",
            "--bare",
            "--filter=tree:0",
            REPOSITORY_URL,
            ".",
        )
        revision = git("rev-parse", "--verify", f"{args.revision}^{{commit}}")
        if f'rev = "{revision}";' in original_package.decode():
            print(f"RPCS3 {revision} is up to date")
            return

        modules = {}
        for entry in git(
            "config",
            f"--blob={revision}:.gitmodules",
            "--get-regexp",
            r"^submodule\..*\.(path|url)$",
        ).splitlines():
            key, value = entry.split(maxsplit=1)
            name, field = key.rsplit(".", 1)
            modules.setdefault(name, {})[field] = value
        # Some submodule URLs are relative to the RPCS3 repository.
        urls = {
            module["path"]: urljoin(f"{REPOSITORY_URL}/", module["url"])
            for module in modules.values()
        }

        updated = {}
        for path in current:
            tree_entry = git("ls-tree", revision, path).split()
            if tree_entry[:2] != ["160000", "commit"] or path not in urls:
                raise RuntimeError(f"Expected an upstream submodule at {path}")
            url = re.fullmatch(
                r"https://github\.com/([^/]+)/([^/]+?)(?:\.git)?", urls[path]
            )
            if url is None:
                raise RuntimeError(f"Unsupported submodule URL at {path}: {urls[path]}")
            owner, repo = url.groups()
            pin = {"owner": owner, "repo": repo, "rev": tree_entry[2]}
            if pin.items() <= current[path].items():
                updated[path] = current[path]
                continue
            archive = f"https://codeload.github.com/{owner}/{repo}/tar.gz/{pin['rev']}"
            prefetched = subprocess.check_output(
                [
                    "nix",
                    "store",
                    "prefetch-file",
                    "--json",
                    "--name",
                    "source",
                    "--unpack",
                    archive,
                ],
                text=True,
            )
            updated[path] = {**pin, "hash": json.loads(prefetched)["hash"]}

        tag = git("describe", "--tags", "--abbrev=0", "--match=v*", revision)
        if not re.fullmatch(r"v[0-9]+(\.[0-9]+)+", tag):
            raise RuntimeError(f"Unexpected RPCS3 release tag: {tag!r}")
        date = git("show", "--no-patch", "--format=%cs", revision)

    try:
        pins_path.write_text(json.dumps(updated, indent=2, sort_keys=True) + "\n")
        subprocess.run(
            [
                "update-source-version",
                "rpcs3-git",
                f"{tag.removeprefix('v')}-unstable-{date}",
                f"--file={package_path}",
                # Same-day upstream commits share a version but still need new pins.
                "--ignore-same-version",
                f"--rev={revision}",
            ],
            check=True,
        )
    except BaseException:
        # A failed fetch must not leave the package and dependency pins out of sync.
        package_path.write_bytes(original_package)
        pins_path.write_bytes(original_pins)
        raise


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"RPCS3 update failed: {error}")
