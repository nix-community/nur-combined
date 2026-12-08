#!/usr/bin/env python3
import json
import re
import subprocess
import sys
from pathlib import Path


REPO = "https://github.com/shinycake/quill.git"
ATTR = "quill-telegram"
VERSION_RE = re.compile(r"\d{4}\.\d{3,4}\.\d+")
FAKE_HASH = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="


def output(*args: str) -> str:
    return subprocess.check_output(args, text=True).strip()


def latest_version() -> str:
    refs = output("git", "ls-remote", "--tags", REPO)
    versions = []
    for line in refs.splitlines():
        ref = line.split()[-1]
        tag = ref.removeprefix("refs/tags/")
        if tag.startswith("v") and VERSION_RE.fullmatch(tag[1:]):
            versions.append(tuple(int(part) for part in tag[1:].split(".")))
    if not versions:
        raise RuntimeError("no stable Quill release tags found")
    newest = max(versions)
    return ".".join(str(part) for part in newest)


def requested_version(args: list[str]) -> str | None:
    version = None
    i = 0
    while i < len(args):
        arg = args[i]
        if arg == "--version" and i + 1 < len(args):
            version = args[i + 1]
            i += 2
            continue
        if arg.startswith("--version="):
            version = arg.split("=", 1)[1]
        elif not arg.startswith("-"):
            version = arg
        i += 1
    if version:
        version = version.removeprefix("v")
        if not VERSION_RE.fullmatch(version):
            raise RuntimeError(f"invalid Quill version: {version}")
    return version


def prefetch(url: str, *, unpack: bool = False) -> dict[str, str]:
    args = ["nix", "store", "prefetch-file", "--json", "--hash-type", "sha256"]
    if unpack:
        args.append("--unpack")
    args.append(url)
    return json.loads(output(*args))


def replace_once(text: str, pattern: str, replacement: str, what: str) -> str:
    updated, count = re.subn(pattern, replacement, text, count=1)
    if count != 1:
        raise RuntimeError(f"could not update {what} in package.nix")
    return updated


def resolve_cargo_hash(package: Path, text: str, repo_root: Path) -> str:
    text = replace_once(
        text,
        r'(?m)(  cargoHash = )"[^"]+";',
        rf'\g<1>"{FAKE_HASH}";',
        "cargo hash placeholder",
    )
    package.write_text(text)
    result = subprocess.run(
        ["nix", "build", f".#{ATTR}.cargoDeps", "--no-link", "--print-out-paths"],
        cwd=repo_root,
        capture_output=True,
        text=True,
    )
    output = result.stdout + result.stderr
    match = re.search(r"got:\s+(sha256-[A-Za-z0-9+/=]+)", output)
    if not match:
        raise RuntimeError(f"could not resolve cargoHash from nix build:\n{output}")
    return match.group(1)


def main() -> int:
    if any(arg in ("-h", "--help") for arg in sys.argv[1:]):
        print("usage: update-quill-telegram [VERSION]")
        return 0

    try:
        repo_root = Path(output("git", "rev-parse", "--show-toplevel"))
    except subprocess.CalledProcessError:
        repo_root = Path(__file__).resolve().parent
    package = repo_root / "by-name/qu/quill-telegram/package.nix"
    text = package.read_text()
    current = re.search(r'(?m)^  version = "([^"]+)";', text)
    if not current:
        raise RuntimeError("could not read the current version from package.nix")
    current_version = current.group(1)

    target = requested_version(sys.argv[1:])
    target = target or latest_version()
    print(f"Current version: {current_version}")
    print(f"Target version:  {target}")
    if current_version == target:
        print("quill-telegram is already up to date")
        return 0

    source_url = f"https://github.com/shinycake/quill/archive/refs/tags/v{target}.tar.gz"
    source = prefetch(source_url, unpack=True)
    source_dir = Path(source["storePath"])

    rust_manifest = (source_dir / "rust-toolchain.toml").read_text()
    rust_version = re.search(r'(?m)^channel = "([^"]+)"', rust_manifest)
    if not rust_version:
        raise RuntimeError("could not read the Rust channel from rust-toolchain.toml")
    rust_version = rust_version.group(1)

    pins = (source_dir / "src/pins.rs").read_text()
    tdlib_version = re.search(r'TDLIB_CMAKE_VERSION: &str = "([^"]+)"', pins)
    tdlib_rev = re.search(r'TDLIB_GIT_COMMIT: &str = "([0-9a-f]+)"', pins)
    if not tdlib_version or not tdlib_rev:
        raise RuntimeError("could not read the TDLib pins from src/pins.rs")
    tdlib_version = tdlib_version.group(1)
    tdlib_rev = tdlib_rev.group(1)

    current_rust_version = re.search(r'(?m)^  rustVersion = "([^"]+)";', text)
    current_rust_hash = re.search(r'(?m)^  rustToolchainHash = "([^"]+)";', text)
    if (
        current_rust_version
        and current_rust_version.group(1) == rust_version
        and current_rust_hash
    ):
        rust_hash = current_rust_hash.group(1)
    else:
        rust_url = (
            "https://static.rust-lang.org/dist/"
            f"rust-{rust_version}-aarch64-apple-darwin.tar.xz"
        )
        rust_hash = prefetch(rust_url)["hash"]
    tdlib_url = f"https://github.com/tdlib/td/archive/{tdlib_rev}.tar.gz"
    tdlib_hash = prefetch(tdlib_url, unpack=True)["hash"]

    text = replace_once(
        text,
        r'(?m)^(  version = )"[^"]+";',
        rf'\g<1>"{target}";',
        "version",
    )
    text = replace_once(
        text,
        r'(?s)(src = fetchFromGitHub \{.*?rev = "v\$\{version\}";\s*hash = ")[^"]+(";)',
        rf"\g<1>{source['hash']}\g<2>",
        "Quill source hash",
    )
    text = replace_once(
        text,
        r'(?m)^(  rustVersion = )"[^"]+";',
        rf'\g<1>"{rust_version}";',
        "Rust version",
    )
    text = replace_once(
        text,
        r'(?m)^(  rustToolchainHash = )"[^"]+";',
        rf'\g<1>"{rust_hash}";',
        "Rust toolchain hash",
    )
    text = replace_once(
        text,
        r'(?m)^(  tdlibVersion = )"[^"]+";',
        rf'\g<1>"{tdlib_version}";',
        "TDLib version",
    )
    text = replace_once(
        text,
        r'(?m)^(  tdlibRev = )"[^"]+";',
        rf'\g<1>"{tdlib_rev}";',
        "TDLib revision",
    )
    text = replace_once(
        text,
        r'(?m)^(  tdlibHash = )"[^"]+";',
        rf'\g<1>"{tdlib_hash}";',
        "TDLib hash",
    )
    cargo_hash = resolve_cargo_hash(package, text, repo_root)
    text = replace_once(
        text,
        r'(?m)(  cargoHash = )"[^"]+";',
        rf'\g<1>"{cargo_hash}";',
        "cargo hash",
    )
    package.write_text(text)
    print(f"Updated quill-telegram to {target} (Rust {rust_version}, TDLib {tdlib_version})")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except subprocess.CalledProcessError as error:
        print(f"command failed with status {error.returncode}: {error.cmd}", file=sys.stderr)
        raise SystemExit(error.returncode)
    except Exception as error:
        print(f"error: {error}", file=sys.stderr)
        raise SystemExit(1)
