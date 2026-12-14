#!/usr/bin/env python3
"""Pin the newest successfully published NixBox release and its Cargo lock."""
import argparse
import base64
import json
import os
from pathlib import Path
import re
import subprocess
import tomllib
import urllib.parse
import urllib.request
import urllib.error

UPSTREAM = "SINGH-RAJVEER/nixbox"
ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / "pkgs" / "nixbox"


def api(path):
    request = urllib.request.Request(
        "https://api.github.com/repos/" + UPSTREAM + "/" + path,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "rajveer-nur-release-updater",
            **({"Authorization": "Bearer " + os.environ["GH_TOKEN"]} if os.getenv("GH_TOKEN") else {}),
        },
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def version_key(version):
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("Expected a stable semantic version: " + version)
    return tuple(int(part) for part in version.split("."))


def release():
    # A tag is created before publishing finishes upstream. Require a green
    # publish run as well, so a partial crates.io release is never selected.
    runs = api("actions/workflows/publish.yml/runs?branch=master&event=push&status=success&per_page=100")["workflow_runs"]
    for run in runs:
        revision = run["head_sha"]
        content = api("contents/Cargo.toml?ref=" + revision)
        version = tomllib.loads(base64.b64decode(content["content"]).decode())["workspace"]["package"]["version"]
        if not re.fullmatch(r"\d+\.\d+\.\d+", version):
            continue
        try:
            tag = api("git/ref/tags/" + urllib.parse.quote("v" + version, safe=""))["object"]
        except urllib.error.HTTPError as error:
            if error.code == 404:
                continue
            raise
        while tag["type"] == "tag":
            tag = api("git/tags/" + tag["sha"])["object"]
        if tag["type"] == "commit" and tag["sha"] == revision:
            return version, revision
    raise RuntimeError("No successful publish run with a matching release tag was found")


def nightly_key(version):
    match = re.fullmatch(r"\d+\.\d+\.\d+-nightly\.(\d{8}T\d{6}Z)\.(\d+)", version)
    if not match:
        raise ValueError("Unexpected NixBox Nightly version: " + version)
    return (int(match[2]), match[1])


def nightly_release():
    # The fixed Nightly release page moves after publishing. Its Current build
    # link, not the fixed nightly Git tag, identifies the actual source.
    page = api("releases/tags/nightly")
    if page.get("draft") or not page.get("prerelease") or not page.get("published_at"):
        raise RuntimeError("NixBox Nightly is not published")
    prefix = re.escape("https://github.com/" + UPSTREAM + "/tree/")
    tags = re.findall(r"^Current build: \[[^\]\r\n]+\]\(" + prefix
                      + r"(nightly-\d{8}T\d{6}Z\.\d+)\)\.", page["body"], re.MULTILINE)
    if len(tags) != 1:
        raise RuntimeError("Could not identify the immutable NixBox Nightly tag")
    tag = tags[0]
    ref = api("git/ref/tags/" + urllib.parse.quote(tag, safe=""))["object"]
    while ref["type"] == "tag":
        ref = api("git/tags/" + ref["sha"])["object"]
    if ref["type"] != "commit" or not re.fullmatch(r"[0-9a-f]{40}", ref["sha"]):
        raise RuntimeError("NixBox Nightly tag does not resolve to a commit")
    revision = ref["sha"]
    content = api("contents/Cargo.toml?ref=" + revision)
    version = tomllib.loads(base64.b64decode(content["content"]).decode())["workspace"]["package"]["version"]
    nightly_key(version)
    if not version.endswith(tag.removeprefix("nightly-")):
        raise RuntimeError("NixBox Nightly tag and workspace version disagree")
    return version, revision


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="Report the release without downloading or writing it")
    parser.add_argument("--channel", choices=("stable", "nightly"), default="stable")
    args = parser.parse_args()
    nightly = args.channel == "nightly"
    target = PACKAGE / "nightly" if nightly else PACKAGE
    version, revision = nightly_release() if nightly else release()
    key = nightly_key if nightly else version_key
    pin_path = target / "source.json"
    current = json.loads(pin_path.read_text()) if pin_path.exists() else None
    if current is None and not nightly:
        raise RuntimeError("Stable source pin is missing")
    if current:
        if key(version) < key(current["version"]):
            raise RuntimeError("Refusing to downgrade from " + current["version"] + " to " + version)
        if version == current["version"] and revision != current["rev"]:
            raise RuntimeError("Release tag changed for an already packaged version")
        if revision == current["rev"]:
            print("NixBox " + version + " is already packaged")
            return
    old = current["version"] if current else "(not pinned yet)"
    print("Updating NixBox " + args.channel + " from " + old + " to " + version + " (" + revision + ")")
    if args.dry_run:
        return
    archive = "https://github.com/" + UPSTREAM + "/archive/" + revision + ".tar.gz"
    fetched = json.loads(subprocess.check_output([
        "nix", "--extra-experimental-features", "nix-command", "store", "prefetch-file",
        "--unpack", "--json", "--name", "source", archive,
    ], text=True))
    source = Path(fetched["storePath"])
    manifest = tomllib.loads((source / "Cargo.toml").read_text())
    workspace_package = manifest["workspace"]["package"]
    if workspace_package["version"] != version:
        raise RuntimeError("Fetched source version does not match the release")
    license_id = workspace_package.get("license")
    if license_id not in ("Apache-2.0", "GPL-3.0-or-later"):
        raise RuntimeError(f"Unsupported NixBox release license: {license_id!r}")
    cli_manifest = tomllib.loads((source / "crates/nixbox-cli/Cargo.toml").read_text())
    bin_names = [entry.get("name") for entry in cli_manifest.get("bin", [])]
    cli_bins = [name for name in ("nixbox-cli", "nb") if name in bin_names]
    if not cli_bins or len(cli_bins) != len(bin_names):
        raise RuntimeError("Unexpected NixBox CLI binaries; update packaging before proceeding")
    lock_bytes = (source / "Cargo.lock").read_bytes()
    lock = tomllib.loads(lock_bytes.decode())
    if any(p.get("source", "").startswith("git+") for p in lock["package"]):
        raise RuntimeError("New Git dependencies require explicit cargoLock.outputHashes; update packaging before proceeding")
    updated = {"version": version, "rev": revision, "hash": fetched["hash"], "license": license_id, "cliBins": cli_bins}
    target.mkdir(parents=True, exist_ok=True)
    (target / "Cargo.lock").write_bytes(lock_bytes)
    pin_path.write_text(json.dumps(updated, indent=2) + "\n")


if __name__ == "__main__":
    main()
