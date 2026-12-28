#!/usr/bin/env python3
"""Bump packages listed in updates.nix.

Inputs:
  updates.nix, read with `nix eval --file ./updates.nix --json`.
  Each item has attribute, file, owner, repo, kind, asset.

  kind = "github-asset":
    latest GitHub release tag, with one leading "v" removed, is the new version.
    The file is downloaded from
    https://github.com/<owner>/<repo>/releases/download/v<version>/<asset>
    where "{version}" inside asset is replaced. version and the first
    hash = "sha256-..." line in the nix file are rewritten.
    `nix store prefetch-file --name source --hash-type sha256 --json` supplies
    the hash.

  Opt-in github-asset rules set tagPrefix (possibly empty), versionPattern
  and optionally findAsset to select a stable platform build. The release
  digest must match the download. sourceArchive pins a second archive of
  the same tag for notices or resources. github-archive tracks only the
  flat GitHub source tarball, with no Cargo regeneration.

  kind = "cc-switch":
    stable vX.Y.Z source plus independently verified Cargo and pnpm fixed outputs.

  kind = "github-source":
    same version rule. The fetchFromGitHub hash is taken from
    `nix flake prefetch github:<owner>/<repo>/v<version>`.
    Cargo.lock beside the nix file is regenerated with cargo generate-lockfile
    on that tag. This is how crm opts in. There is no separate cargoHash line.

  kind = "typora-plugin":
    update only pluginVersion and the plugin source block in sources.nix.
    Preserve the actual release tag (with or without v), require the matching
    release asset, and leave the historical Typora editor and architecture
    hashes pinned. CI validates the updated package before committing to main.

  kind = "github-rev":
    latest commit on the default branch. When that SHA differs from any
    `rev`, every rev and every sha256 hash in the file are rewritten to
    that commit. The hash comes from
    `nix flake prefetch github:<owner>/<repo>/<rev>`, which matches
    fetchFromGitHub. A version of the form 0-unstable-YYYY-MM-DD is set
    from the committer date. Hashes already in the file are left alone
    until that rewrite.

  kind = "github-version":
    latest GitHub release tag. One leading "v" is ignored, and a trailing
    "-<digits>" package release is removed. Only the first
    version = "..." assignment is rewritten. Nothing is downloaded and no
    hash line is changed.

  kind = "http-version":
    When versionPattern is set, GET versionUrl and take the first
    capture group. Otherwise HEAD versionUrl and read versionHeader
    (Qoder CN publishes x-oss-meta-version on the latest deb).
    version and the first hash = "sha256-..." line are rewritten from
    fileUrl, with "{version}" replaced. The nix expression keeps the
    version in the download URL, so that line is not edited separately.

  kind = "ohos-sdk":
    Read AUR .SRCINFO as data. Check the public SDK archive against the
    Huawei Cloud checksum and prefetch it before changing version, URL and hash.

  kind = "huawei-archive", "deveco-cli", "deveco-hypium":
    Verify operator-provided ZIPs in DEVECO_ARCHIVE_DIR with Huawei's
    .sha256 files, resolve the stable npm lock, or pin matching Python wheels.

  --check reports available versions without downloading or writing packages.
  Optional positional attributes restrict both checks and updates to listed items.
  UPDATE_KINDS, if set, is a comma-separated subset of kinds to process.
  The daily cron selects github-rev,http-version,github-version,daily.
  'daily' includes individual entries marked daily. An empty value selects all.
  GitHub API calls send Authorization: Bearer $GITHUB_TOKEN when that
  variable is set. Actions otherwise shares the unauthenticated rate limit.

A package that is not listed is never modified.

Outputs:
  rewritten Nix files and associated lock files and JSON manifests.
  The workflow commits those files and pushes them to main only when the
  worktree changed. It does not open a pull request and does not force-push.
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import re
import subprocess
import tempfile
import urllib.request
from pathlib import Path

from deveco_archives import update_archives
from deveco_cli import update_deveco_cli
from deveco_hypium import update_hypium

ROOT = Path(__file__).resolve().parents[1]


def run(cmd, **kwargs):
    return subprocess.check_output(cmd, text=True, **kwargs)


def load_updates():
    raw = run(
        [
            "nix",
            "--extra-experimental-features",
            "nix-command flakes",
            "eval",
            "--file",
            str(ROOT / "updates.nix"),
            "--json",
        ]
    )
    return json.loads(raw)


def github_json(url: str) -> dict | list:
    headers = {
        "Accept": "application/vnd.github+json",
        "User-Agent": "nur-packages-update",
    }
    token = os.environ.get("GITHUB_TOKEN", "").strip()
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req) as resp:
        return json.load(resp)


def latest_release(owner: str, repo: str) -> dict:
    url = f"https://api.github.com/repos/{owner}/{repo}/releases/latest"
    return github_json(url)


def latest_version(owner: str, repo: str) -> str:
    tag = latest_release(owner, repo)["tag_name"]
    return tag[1:] if tag.startswith("v") else tag


def current_version(text: str) -> str:
    match = re.search(r'version = "([^"]+)";', text)
    if not match:
        raise SystemExit("version assignment not found")
    return match.group(1)


def current_revs(text: str) -> list[str]:
    return re.findall(r'rev = "([0-9a-fA-F]+)";', text)


def latest_commit(owner: str, repo: str) -> tuple[str, str]:
    url = f"https://api.github.com/repos/{owner}/{repo}/commits/HEAD"
    data = github_json(url)
    day = data["commit"]["committer"]["date"][:10]
    return data["sha"], day


def replace_once(text: str, pattern: str, repl: str, label: str) -> str:
    new, count = re.subn(pattern, repl, text, count=1)
    if count != 1:
        raise SystemExit(f"expected one {label}, found {count}")
    return new


def prefetch_url(url: str) -> str:
    raw = run(
        [
            "nix",
            "--extra-experimental-features",
            "nix-command flakes",
            "store",
            "prefetch-file",
            # A URL basename can contain characters such as '@' that Nix rejects.
            "--name",
            "source",
            "--hash-type",
            "sha256",
            "--json",
            url,
        ]
    )
    return json.loads(raw)["hash"]


def prefetch_tree(owner: str, repo: str, ref: str) -> dict:
    raw = run(
        [
            "nix",
            "--extra-experimental-features",
            "nix-command flakes",
            "flake",
            "prefetch",
            "--json",
            f"github:{owner}/{repo}/{ref}",
        ]
    )
    return json.loads(raw)


def prefetch_github_ref(owner: str, repo: str, ref: str) -> str:
    return prefetch_tree(owner, repo, ref)["hash"]


def prefetch_github(owner: str, repo: str, version: str) -> str:
    return prefetch_github_ref(owner, repo, f"v{version}")


def regenerate_cargo_lock(owner: str, repo: str, version: str, dest: Path) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        archive = Path(tmp) / "src.tar.gz"
        url = f"https://github.com/{owner}/{repo}/archive/refs/tags/v{version}.tar.gz"
        subprocess.check_call(["curl", "-fsSL", "-o", str(archive), url])
        subprocess.check_call(["tar", "-xzf", str(archive), "-C", tmp])
        src = next(Path(tmp).glob(f"{repo}-*"))
        subprocess.check_call(
            [
                "nix",
                "--extra-experimental-features",
                "nix-command flakes",
                "shell",
                "github:NixOS/nixpkgs/nixos-26.05#cargo",
                "github:NixOS/nixpkgs/nixos-26.05#rustc",
                "--command",
                "cargo",
                "generate-lockfile",
            ],
            cwd=src,
        )
        dest.write_bytes((src / "Cargo.lock").read_bytes())


def version_key(version: str) -> tuple[int, ...]:
    # All opted-in versions consist of numeric components (including bun.N).
    return tuple(map(int, re.findall(r"[0-9]+", version)))


def checked_release(item: dict) -> tuple[str, str, str | None]:
    """Select a stable release with the exact platform asset and its GitHub digest."""
    owner, repo = item["owner"], item["repo"]
    if item.get("findAsset"):
        releases = github_json(f"https://api.github.com/repos/{owner}/{repo}/releases?per_page=100")
    else:
        releases = [latest_release(owner, repo)]

    prefix = item["tagPrefix"]
    pattern = item.get("versionPattern", r"[0-9]+\.[0-9]+\.[0-9]+")
    candidates = []
    for release in releases:
        tag = release["tag_name"]
        if release.get("draft") or release.get("prerelease") or not tag.startswith(prefix):
            continue
        version = tag[len(prefix):]
        if not re.fullmatch(pattern, version):
            continue
        if item["kind"] == "github-archive":
            return version, f"https://github.com/{owner}/{repo}/archive/{tag}.tar.gz", None
        name = item["asset"].format(version=version)
        for asset in release["assets"]:
            if asset["name"] == name:
                url = f"https://github.com/{owner}/{repo}/releases/download/{tag}/{name}"
                candidates.append((version, url, asset.get("digest")))
    if not candidates:
        raise SystemExit(f"{item['attribute']}: no stable release matching tag and Linux asset")
    version, url, digest = max(candidates, key=lambda row: version_key(row[0]))
    if not re.fullmatch(r"sha256:[0-9a-fA-F]{64}", digest or ""):
        raise SystemExit(f"{item['attribute']}: missing or invalid release SHA-256")
    sri = "sha256-" + base64.b64encode(bytes.fromhex(digest[7:])).decode()
    return version, url, sri


def update_asset(item: dict) -> bool:
    path = ROOT / item["file"]
    text = path.read_text()
    current = current_version(text)
    owner, repo = item["owner"], item["repo"]
    if "tagPrefix" in item:
        version, url, expected = checked_release(item)
        if version_key(version) < version_key(current):
            print(f"{item['attribute']}: keeping {current}, release {version} is older")
            return False
    else:
        # Existing recipes use v-prefixed URLs even if the API tag omits the v.
        version = latest_version(owner, repo)
        asset = item["asset"].format(version=version)
        url = f"https://github.com/{owner}/{repo}/releases/download/v{version}/{asset}"
        expected = None
    print(f"{item['attribute']}: {current} -> {version}")
    if version == current:
        if expected and f'hash = "{expected}";' not in text:
            raise SystemExit(f"{item['attribute']}: digest changed without a version bump")
        return False

    sri = prefetch_url(url)
    if expected is not None and sri != expected:
        raise SystemExit(f"{item['attribute']}: release SHA-256 mismatch")
    pins = {"version": version, "hash": sri}
    if item.get("sourceArchive"):
        tag = item["tagPrefix"] + version
        pins["sourceHash"] = prefetch_url(
            f"https://codeload.github.com/{owner}/{repo}/tar.gz/refs/tags/{tag}"
        )
    for key, value in pins.items():
        if key != "version" and not re.fullmatch(r"sha256-[A-Za-z0-9+/]{43}=", value):
            raise SystemExit(f"{item['attribute']}: invalid {key}")
        text, count = re.subn(rf'(?m)^(\s*){key} = "[^"]+";',
                              lambda m: f'{m[1]}{key} = "{value}";', text)
        if count != 1:
            raise SystemExit(f"{item['attribute']}: expected one {key}, found {count}")
    path.write_text(text)
    return True


def update_cc(item: dict) -> bool:
    from cc_pins import pin

    version = latest_version(item["owner"], item["repo"])
    current = current_version((ROOT / item["file"]).read_text())
    if current == version:
        return False
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or (
        tuple(map(int, version.split("."))) <= tuple(map(int, current.split(".")))
    ):
        raise SystemExit("unexpected CC Switch release")
    print(f"cc-switch: {current} -> {version}", flush=True)
    source = prefetch_github(item["owner"], item["repo"], version)
    pin(ROOT, item, version, source)
    return True


def update_source(item: dict) -> bool:
    path = ROOT / item["file"]
    text = path.read_text()
    current = current_version(text)
    version = latest_version(item["owner"], item["repo"])
    print(f"{item['attribute']}: {current} -> {version}")
    if version == current:
        return False
    sri = prefetch_github(item["owner"], item["repo"], version)
    text = replace_once(text, r'version = "[^"]+";', f'version = "{version}";', "version")
    text = replace_once(text, r'hash = "sha256-[^"]+";', f'hash = "{sri}";', "hash")
    path.write_text(text)
    regenerate_cargo_lock(item["owner"], item["repo"], version, path.parent / "Cargo.lock")
    return True


def update_rev(item: dict) -> bool:
    path = ROOT / item["file"]
    text = path.read_text()
    current = current_revs(text)
    if not current:
        raise SystemExit("rev assignment not found")
    rev, day = latest_commit(item["owner"], item["repo"])
    print(f"{item['attribute']}: {', '.join(current)} -> {rev}")
    if all(item_rev == rev for item_rev in current):
        return False
    if not re.fullmatch(r"[0-9a-fA-F]{40}", rev) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", day):
        raise SystemExit(f"{item['attribute']}: invalid commit or date")
    if item.get("cargoLock"):
        import tomllib

        tree = prefetch_tree(item["owner"], item["repo"], rev)
        sri = tree["hash"]
        source = Path(tree["storePath"]) / "Cargo.lock"
        if source.is_symlink():
            raise SystemExit("refusing symlinked Cargo.lock")
        lock = source.read_bytes()
        packages = tomllib.loads(lock.decode()).get("package")
        if not isinstance(packages, list) or not packages:
            raise SystemExit("missing Cargo packages in pinned source")
    else:
        sri = prefetch_github_ref(item["owner"], item["repo"], rev)
    if not re.fullmatch(r"sha256-[A-Za-z0-9+/]{43}=", sri):
        raise SystemExit(f"{item['attribute']}: invalid source SHA-256")
    text, rev_count = re.subn(r'rev = "[0-9a-fA-F]+";', f'rev = "{rev}";', text)
    text, hash_count = re.subn(r'hash = "sha256-[^"]+";', f'hash = "{sri}";', text)
    if rev_count < 1 or hash_count != rev_count:
        raise SystemExit(
            f"expected matching rev and hash assignments, found {rev_count} rev and {hash_count} hash"
        )
    version_pattern = r'version = "0-unstable-\d{4}-\d{2}-\d{2}";'
    if re.search(version_pattern, text):
        text = replace_once(
            text,
            version_pattern,
            f'version = "0-unstable-{day}";',
            "version",
        )
    if item.get("cargoLock"):
        lock_path = path.with_name("Cargo.lock")
        previous = lock_path.read_bytes()
        lock_path.write_bytes(lock)
        try:
            path.write_text(text)
        except OSError:
            lock_path.write_bytes(previous)
            raise
    else:
        path.write_text(text)
    return True


def version_from_body(body: str, pattern: str) -> str:
    match = re.search(pattern, body)
    if not match:
        raise SystemExit("versionPattern did not match the version document")
    value = match.group(1).strip()
    if not value:
        raise SystemExit("versionPattern matched an empty version")
    return value


def latest_http_version(item: dict) -> str:
    pattern = (item.get("versionPattern") or "").strip()
    if pattern:
        req = urllib.request.Request(
            item["versionUrl"],
            headers={"User-Agent": "nur-packages-update"},
        )
        with urllib.request.urlopen(req) as resp:
            body = resp.read().decode("utf-8", "replace")
        return version_from_body(body, pattern)
    req = urllib.request.Request(
        item["versionUrl"],
        method="HEAD",
        headers={"User-Agent": "nur-packages-update"},
    )
    with urllib.request.urlopen(req) as resp:
        value = resp.headers.get(item["versionHeader"])
    if not value or not str(value).strip():
        raise SystemExit(
            f"header {item['versionHeader']} missing from {item['versionUrl']}"
        )
    return str(value).strip()


def update_http_version(item: dict) -> bool:
    path = ROOT / item["file"]
    text = path.read_text()
    current = current_version(text)
    version = latest_http_version(item)
    print(f"{item['attribute']}: {current} -> {version}")
    if version == current:
        return False
    url = item["fileUrl"].replace("{version}", version)
    sri = prefetch_url(url)
    text = replace_once(text, r'version = "[^"]+";', f'version = "{version}";', "version")
    text = replace_once(text, r'hash = "sha256-[^"]+";', f'hash = "{sri}";', "hash")
    path.write_text(text)
    return True


def read_sdk_metadata(url: str) -> str:
    request = urllib.request.Request(url, headers={"User-Agent": "nur-packages-update"})
    with urllib.request.urlopen(request, timeout=30) as response:
        data = response.read(65537)
    if len(data) > 65536:
        raise SystemExit("ohos-sdk: unexpectedly large metadata")
    return data.decode()


def update_ohos_sdk(item: dict, *, check: bool = False) -> bool:
    """Track the public Linux SDK without evaluating any AUR shell code."""
    path = ROOT / item["file"]
    text = path.read_text()
    current = current_version(text)
    metadata = read_sdk_metadata(item["versionUrl"])

    def field(name: str) -> str:
        values = re.findall(rf"(?m)^[ \t]*{name} = (.*)$", metadata)
        if len(values) != 1:
            raise SystemExit(f"ohos-sdk: expected one {name} in .SRCINFO")
        return values[0].strip()

    version = field("pkgver")
    if field("pkgname") != "ohos-sdk" or not re.fullmatch(r"[0-9]+(?:\.[0-9]+){3}", version):
        raise SystemExit("ohos-sdk: unexpected package or version")
    if version_key(version) < version_key(current):
        raise SystemExit("ohos-sdk: refusing a downgrade")
    url = field("source").split("::")[-1]
    if not re.fullmatch(
        r"https://mirrors\.huaweicloud\.com/openharmony/os/[0-9]+(?:\.[0-9]+)+-Release/"
        r"ohos-sdk-windows_linux-public(?:_[0-9]{8})?\.tar\.gz", url
    ):
        raise SystemExit("ohos-sdk: unexpected public SDK source")
    digest = field("sha256sums")
    if not re.fullmatch(r"[a-f0-9]{64}", digest) or read_sdk_metadata(url + ".sha256").strip() != digest:
        raise SystemExit("ohos-sdk: AUR and Huawei Cloud checksums disagree")
    sri = "sha256-" + base64.b64encode(bytes.fromhex(digest)).decode()
    print(f"ohos-sdk: {current} -> {version}")
    if current == version:
        if f'url = "{url}";' not in text or f'hash = "{sri}";' not in text:
            raise SystemExit("ohos-sdk: source changed without a version bump")
        return False
    if check:
        return False
    if prefetch_url(url) != sri:
        raise SystemExit("ohos-sdk: downloaded archive failed SHA-256 verification")
    for key, value in (("version", version), ("url", url), ("hash", sri)):
        text = replace_once(text, rf'{key} = "[^"]+";', f'{key} = "{value}";', key)
    path.write_text(text)
    return True


def update_typora_plugin(item: dict) -> bool:
    """Update only the plugin release; the historical free editor stays pinned."""
    path = ROOT / item["file"]
    text = path.read_text()
    versions = re.findall(r'pluginVersion = "([^"]+)";', text)
    blocks = list(re.finditer(r'(?ms)^  plugin = \{\n.*?^  \};', text))
    if len(versions) != 1 or len(blocks) != 1:
        raise SystemExit("expected one pluginVersion and one plugin source block")

    release = latest_release(item["owner"], item["repo"])
    tag = release["tag_name"]
    if not re.fullmatch(r"v?\d+\.\d+\.\d+", tag):
        raise SystemExit(f"unexpected Typora plugin release tag: {tag}")
    version = tag.removeprefix("v")
    print(f"{item['attribute']} plugin: {versions[0]} -> {version}")
    if version == versions[0]:
        return False

    asset = item["asset"].replace("{version}", version)
    if not any(entry["name"] == asset for entry in release["assets"]):
        raise SystemExit(f"Typora plugin release {tag} has no {asset}")
    url = (f"https://github.com/{item['owner']}/{item['repo']}"
           f"/releases/download/{tag}/{asset}")
    sri = prefetch_url(url)
    if not re.fullmatch(r"sha256-[A-Za-z0-9+/]{43}=", sri):
        raise SystemExit("unexpected SHA-256 hash from prefetch-file")
    match = blocks[0]
    block = match.group()
    for pattern, value, label in [
        (r'url = "[^"]+";', f'url = "{url}";', "plugin URL"),
        (r'hash = "sha256-[^"]+";', f'hash = "{sri}";', "plugin hash"),
    ]:
        block, count = re.subn(pattern, lambda _: value, block)
        if count != 1:
            raise SystemExit(f"expected one {label}, found {count}")
    text = text[:match.start()] + block + text[match.end():]
    text = re.sub(r'pluginVersion = "[^"]+";',
                  f'pluginVersion = "{version}";', text)
    path.write_text(text)
    return True


RELEASE_VERSION = re.compile(r"v?(?P<version>\d+\.\d+\.\d+\.\d+)(?:-\d+)?\Z")


def release_version(owner: str, repo: str) -> str:
    tag = str(latest_release(owner, repo)["tag_name"]).strip()
    match = RELEASE_VERSION.fullmatch(tag)
    if not match or "://" in tag or "/" in tag:
        raise SystemExit(f"unexpected release tag: {tag}")
    return match.group("version")


def update_release_version(item: dict) -> bool:
    """Rewrite the version string from a public GitHub release tag."""
    path = ROOT / item["file"]
    text = path.read_text()
    current = current_version(text)
    version = release_version(item["owner"], item["repo"])
    print(f"{item['attribute']}: {current} -> {version}")
    if version == current:
        return False
    text = replace_once(text, r'version = "[^"]+";', f'version = "{version}";', "version")
    if "://" in version:
        raise SystemExit("refusing a version that looks like a URL")
    path.write_text(text)
    return True


def update_tools(item: dict, *, check: bool = False) -> bool | None:
    kind = item["kind"]
    if kind == "huawei-archive":
        return update_archives(item, ROOT / item["file"], release_version, check=check)
    if kind == "deveco-cli":
        return update_deveco_cli(item, ROOT, check=check)
    if kind == "deveco-hypium":
        return update_hypium(ROOT / item["file"], prefetch_url, check=check)
    if kind == "ohos-sdk":
        return update_ohos_sdk(item, check=check)
    return None


def check_version(item: dict) -> None:
    """Compare only metadata. Never regenerate a lock file or write a pin."""
    if update_tools(item, check=True) is not None:
        return
    text = (ROOT / item["file"]).read_text()
    kind = item["kind"]
    owner, repo = item["owner"], item["repo"]
    if kind == "github-rev":
        current = ", ".join(dict.fromkeys(current_revs(text)))
        latest, _ = latest_commit(owner, repo)
    elif kind == "typora-plugin":
        current = re.search(r'pluginVersion = "([^"]+)";', text)[1]
        latest = latest_version(owner, repo)
    else:
        current = current_version(text)
        if "tagPrefix" in item:
            latest, _, expected = checked_release(item)
            if latest == current and expected and f'hash = "{expected}";' not in text:
                raise SystemExit(f"{item['attribute']}: digest changed without a version bump")
        elif kind == "http-version":
            latest = latest_http_version(item)
        elif kind == "github-version":
            latest = release_version(owner, repo)
        else:
            latest = latest_version(owner, repo)
    print(f"{item['attribute']}: {current} -> {latest}")


def selected_updates(items):
    allowed = {
        part.strip()
        for part in os.environ.get("UPDATE_KINDS", "").split(",")
        if part.strip()
    }
    return [
        item for item in items
        if not allowed or item["kind"] in allowed or ("daily" in allowed and item.get("daily"))
    ]


def main() -> None:
    parser = argparse.ArgumentParser(description="Check or update packages listed in updates.nix.")
    parser.add_argument("--check", action="store_true", help="only compare upstream metadata")
    parser.add_argument("attributes", nargs="*", help="limit the run to these allow-listed attributes")
    args = parser.parse_args()
    items = load_updates()
    unknown = set(args.attributes) - {item["attribute"] for item in items}
    if unknown:
        parser.error("unknown attributes: " + ", ".join(sorted(unknown)))
    changed = False
    errors = []
    if args.attributes:
        items = [item for item in items if item["attribute"] in args.attributes]
    for item in selected_updates(items):
        kind = item["kind"]
        if args.check:
            try:
                check_version(item)
            except (OSError, ValueError, KeyError, SystemExit) as error:
                errors.append(f"{item['attribute']}: {error}")
            continue
        tool_update = update_tools(item)
        if tool_update is not None:
            changed = tool_update or changed
        elif kind in ("github-asset", "github-archive"):
            changed = update_asset(item) or changed
        elif kind == "cc-switch":
            changed = update_cc(item) or changed
        elif kind == "github-source":
            changed = update_source(item) or changed
        elif kind == "typora-plugin":
            changed = update_typora_plugin(item) or changed
        elif kind == "github-rev":
            changed = update_rev(item) or changed
        elif kind == "http-version":
            changed = update_http_version(item) or changed
        elif kind == "github-version":
            changed = update_release_version(item) or changed
        else:
            raise SystemExit(f"unknown kind {kind} for {item['attribute']}")
    if errors:
        raise SystemExit("\n".join(errors))
    if not args.check and not changed:
        print("no upstream changes")


if __name__ == "__main__":
    main()
