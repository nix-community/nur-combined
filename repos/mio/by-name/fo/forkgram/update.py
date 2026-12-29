#!/usr/bin/env python3
"""Update forkgram together with the dependencies Forkgram pins.

Telegram/build/prepare/prepare.py checks out tg_owt and the Rust helper crates
(tinyasr, tinylid, tmath, tmarkdown) at exact revisions, and the twidget widget
helper builds a Cargo workspace whose lock file this package vendors. Bumping
the app source without moving those pins leaves a source tree whose vendored
dependencies no longer match, so update them all here:

  * nix-update bumps the app version and source hash;
  * the pinned-deps block in package.nix is regenerated from the new
    prepare.py (revision, snapshot version and source hash);
  * the Qt title-bar patch pin is refreshed from the new source's
    ThirdParty/patches submodule and Qt version;
  * the vendored Cargo.lock files are regenerated from the pinned revisions;
  * fixed-output hashes are read back from Nix, so none of this needs a full
    desktop-app build.

Patches still have to be rebased by hand; the script prints what to build.
"""

import base64
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

PKG_REL = "by-name/fo/forkgram/package.nix"
ATTR = "forkgram.unwrapped"
BEGIN = "  # BEGIN pinned-deps\n"
END = "  # END pinned-deps\n"

# Forkgram's Qt patches live in its ThirdParty/patches submodule. 0027 keeps
# NSWindowStyleMaskFullSizeContentView when Qt rebuilds the window style mask.
QT_PATCHES_SUBMODULE = "Telegram/ThirdParty/patches"
QT_PATCH_REPO = "desktop-app/patches"
QT_PATCH_FILE = "0027-preserve-fullsizecontentview-style-mask.patch"
QT_PATCH_REV = re.compile(r'(?m)^  qtPatchesRev = "([^"]+)";')
QT_PATCH_QT = re.compile(r'(?m)^  qtPatchesQt = "([^"]+)";')
QT_PATCH_HASH = re.compile(
    r'(?ms)^(  qtbaseTitlePatch = fetchurl \{.*?^    hash = )"([^"]+)"'
)

# Pin name in package.nix -> upstream source. "stage" names the prepare.py
# entry, whose git checkout gives the revision; "github" sources are fetched
# with fetchFromGitHub (submodules included), the rest with fetchgit.
PINS = [
    ("tgOwt", "https://github.com/desktop-app/tg_owt.git", "stage", "tg_owt"),
    ("tinyasr", "https://github.com/dkaraush/tinyasr.git", "var", "tinyasr"),
    ("tinylid", "https://github.com/dkaraush/tinylid.git", "var", "tinylid"),
    ("tmath", "https://github.com/desktop-app/tmath.git", "var", "tmath"),
    ("tmarkdown", "https://github.com/desktop-app/tmarkdown.git", "var", "tmarkdown"),
]

FAKE_HASH = "sha256-" + "A" * 43 + "="
GOT_HASH = re.compile(r"got:\s+(sha256-[A-Za-z0-9+/]{43}=)")
OUT_PATH = re.compile(r"^(/nix/store/\S+)$", re.M)
VERSION = re.compile(r'(?m)^(      version = )"([^"]+)"')
PIN = re.compile(
    r'(?m)^    (\w+) = \{\n'
    r'      version = "([^"]+)";\n'
    r'      rev = "([^"]+)";\n'
    r'      hash = "([^"]+)";\n'
    r'    \};\n'
)


def repo_root() -> Path:
    try:
        return Path(
            subprocess.check_output(
                ["git", "rev-parse", "--show-toplevel"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
        )
    except (OSError, subprocess.CalledProcessError):
        return Path.cwd()


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def lock_body(text: str) -> str:
    """Cargo's advisory header comments are not part of the locked packages."""
    return "\n".join(line for line in text.splitlines() if not line.startswith("#"))


def write(path: Path, text: str) -> None:
    path.write_text(text, encoding="utf-8")


def nix_build(attr: str) -> tuple[bool, str]:
    proc = subprocess.run(
        ["nix", "build", f".#{ATTR}.{attr}", "--no-link", "--print-out-paths"],
        text=True,
        capture_output=True,
        check=False,
    )
    return proc.returncode == 0, proc.stdout + proc.stderr


def build_error(text: str) -> str:
    tail = [line for line in text.strip().splitlines() if line.strip()][-8:]
    return "\n".join(tail)


def parse_pins(text: str) -> dict[str, dict[str, str]]:
    start = text.index(BEGIN)
    end = text.index(END, start)
    return {
        name: {"version": version, "rev": rev, "hash": hash_}
        for name, version, rev, hash_ in PIN.findall(text[start:end])
    }


def render_pins(pins: dict[str, dict[str, str]]) -> str:
    lines = [BEGIN.rstrip("\n"), "  pins = {"]
    for name, _, _, _ in PINS:
        pin = pins[name]
        lines += [
            f"    {name} = {{",
            f'      version = "{pin["version"]}";',
            f'      rev = "{pin["rev"]}";',
            f'      hash = "{pin["hash"]}";',
            "    };",
        ]
    lines += ["  };", END.rstrip("\n")]
    return "\n".join(lines) + "\n"


def replace_pins(text: str, pins: dict[str, dict[str, str]]) -> str:
    start = text.index(BEGIN)
    end = text.index(END, start) + len(END)
    return text[:start] + render_pins(pins) + text[end:]


def app_version(text: str) -> str:
    block = text[text.index(f'pname = "{ATTR.split(".")[0]}-unwrapped";') :]
    return VERSION.search(block).group(2)


def github_json(url: str):
    request = urllib.request.Request(
        url,
        headers={"Accept": "application/vnd.github+json"},
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def commit_date(url: str, rev: str) -> str:
    repo = url.removesuffix(".git").removeprefix("https://github.com/")
    return github_json(f"https://api.github.com/repos/{repo}/commits/{rev}")[
        "commit"
    ]["committer"]["date"][:10]


def url_sri_sha256(url: str) -> str:
    with urllib.request.urlopen(url, timeout=30) as response:
        digest = hashlib.sha256(response.read()).digest()
    return "sha256-" + base64.b64encode(digest).decode()


def refresh_qt_patch_pin(pkg: Path, src: Path, version: str) -> bool:
    """Move the Qt title-bar patch pin with the app source revision."""
    text = read(pkg)
    qt = re.search(
        r"os\.environ\['QT'\] = '([^']+)'",
        read(src / "Telegram/build/qt_version.py"),
    )
    if not qt:
        raise SystemExit("could not find the Qt version in qt_version.py")
    patch_dir = github_json(
        "https://api.github.com/repos/forkgram/tdesktop/contents/"
        f"{QT_PATCHES_SUBMODULE}?ref=v{version}"
    )
    rev = patch_dir["sha"]
    qt_version = qt.group(1)
    url = (
        f"https://raw.githubusercontent.com/{QT_PATCH_REPO}/{rev}"
        f"/qtbase_{qt_version}/{QT_PATCH_FILE}"
    )
    hash_ = url_sri_sha256(url)
    rev_match = QT_PATCH_REV.search(text)
    qt_match = QT_PATCH_QT.search(text)
    hash_match = QT_PATCH_HASH.search(text)
    if not (rev_match and qt_match and hash_match):
        raise SystemExit(f"could not find the Qt patch pin in {pkg}")
    if (
        rev_match.group(1) == rev
        and qt_match.group(1) == qt_version
        and hash_match.group(2) == hash_
    ):
        return False
    text = QT_PATCH_REV.sub(f'  qtPatchesRev = "{rev}";', text, count=1)
    text = QT_PATCH_QT.sub(f'  qtPatchesQt = "{qt_version}";', text, count=1)
    text = QT_PATCH_HASH.sub(lambda m: m.group(1) + f'"{hash_}"', text, count=1)
    write(pkg, text)
    return True


def snapshot_version(previous: str, date: str) -> str:
    base = previous.split("-unstable-")[0]
    return f"{base}-unstable-{date}"


def source_revisions(src: Path) -> dict[str, str]:
    prepare = read(src / "Telegram/build/prepare/prepare.py")
    revisions = {}
    for name, _, kind, key in PINS:
        if kind == "var":
            match = re.search(rf"(?m)^{key}Revision = '([0-9a-f]{{40}})'", prepare)
        else:
            match = re.search(
                rf"stage\('{key}'.*?git checkout ([0-9a-f]{{40}})",
                prepare,
                re.S,
            )
        if not match:
            raise SystemExit(f"could not find the {name} revision in prepare.py")
        revisions[name] = match.group(1)
    return revisions


def update_lock(lock: Path, generated: str) -> bool:
    if lock_body(generated) == lock_body(read(lock)):
        return False
    write(lock, generated)
    return True


def refresh_speech_lock(pkg_dir: Path, name: str, url: str, rev: str) -> bool:
    """Refresh a vendored crate lock for the revision Forkgram pins."""
    with tempfile.TemporaryDirectory() as tmp:
        checkout = Path(tmp) / name
        subprocess.run(["git", "init", "-q", str(checkout)], check=True)
        subprocess.run(
            ["git", "-C", str(checkout), "remote", "add", "origin", url], check=True
        )
        subprocess.run(
            ["git", "-C", str(checkout), "fetch", "-q", "--depth=1", "origin", rev],
            check=True,
        )
        subprocess.run(
            ["git", "-C", str(checkout), "checkout", "-q", "FETCH_HEAD"], check=True
        )
        if not (checkout / "Cargo.lock").exists():
            subprocess.run(
                [
                    "cargo",
                    "generate-lockfile",
                    "--manifest-path",
                    str(checkout / "Cargo.toml"),
                ],
                check=True,
                env=os.environ | {"CARGO_HOME": str(Path(tmp) / "cargo")},
            )
        return update_lock(pkg_dir / name / "Cargo.lock", read(checkout / "Cargo.lock"))


def refresh_widget_lock(pkg_dir: Path, src: Path) -> bool:
    """Refresh the twidget workspace lock vendored as widget-cargo."""
    return update_lock(
        pkg_dir / "widget-cargo/Cargo.lock",
        read(src / "Telegram/ThirdParty/twidget/rust/Cargo.lock"),
    )


def set_hash(path: Path, kind: str, hash_: str) -> None:
    """Set a fixed-output hash in package.nix after a Nix hash mismatch."""
    text = read(path)
    if kind == "src":
        pattern = re.compile(r'(repo = "tdesktop";\n(?:.*\n)*?\s*hash = ")([^"]+)(")')
    else:
        pattern = re.compile(
            r'(name = "forkgram-widget-helper-cargo-vendor";\n'
            r"\s*src = ./widget-cargo;\n\s*hash = \")([^\"]+)(\")"
        )
    updated, count = pattern.subn(lambda m: m.group(1) + hash_ + m.group(3), text, count=1)
    if count != 1:
        raise SystemExit(f"could not find the {kind} hash in {path}")
    write(path, updated)


def hash_from_nix(attr: str) -> str:
    """Build a fixed-output derivation with a fake hash and read back the real one."""
    ok, output = nix_build(attr)
    if ok:
        raise SystemExit(f"{attr} unexpectedly built with a fake hash")
    match = GOT_HASH.search(output)
    if not match:
        raise SystemExit(f"{attr} failed to build:\n{build_error(output)}")
    return match.group(1)


def ensure_output(pkg: Path, attr: str, kind: str) -> Path:
    """Build a fixed-output derivation, filling in its real hash if needed."""
    ok, output = nix_build(attr)
    if ok:
        return Path(OUT_PATH.findall(output)[-1])
    match = GOT_HASH.search(output)
    if not match:
        raise SystemExit(f"{attr} failed to build:\n{build_error(output)}")
    set_hash(pkg, kind, match.group(1))
    ok, output = nix_build(attr)
    if not ok:
        raise SystemExit(f"{attr} failed after the hash update:\n{build_error(output)}")
    return Path(OUT_PATH.findall(output)[-1])


def pin_src_attr(name: str, kind: str) -> str:
    if kind == "stage":
        return "fixedOutputs.tgOwtSrc"
    return f"fixedOutputs.{name}Src"


def main() -> int:
    root = repo_root()
    pkg = root / PKG_REL
    pkg_dir = pkg.parent

    status = subprocess.run(
        [
            "nix-update",
            "--override-filename",
            PKG_REL,
            ATTR,
            *sys.argv[1:],
        ],
        cwd=root,
        check=False,
    ).returncode
    if status != 0:
        return status

    text = read(pkg)
    src = ensure_output(pkg, "src", "src")
    revisions = source_revisions(src)
    pins = parse_pins(read(pkg))

    changed = refresh_qt_patch_pin(pkg, src, app_version(read(pkg)))
    for name, url, _, _ in PINS:
        rev = revisions[name]
        if pins[name]["rev"] == rev and pins[name]["hash"] != FAKE_HASH:
            continue
        date = commit_date(url, rev)
        pins[name] = {
            "version": snapshot_version(pins[name]["version"], date),
            "rev": rev,
            "hash": FAKE_HASH,
        }
        changed = True

    if changed:
        write(pkg, replace_pins(read(pkg), pins))
        for name, _, kind, _ in PINS:
            if pins[name]["hash"] != FAKE_HASH:
                continue
            pins[name]["hash"] = hash_from_nix(pin_src_attr(name, kind))
            write(pkg, replace_pins(read(pkg), pins))

    for name, url, kind, _ in PINS:
        if kind == "var" and name in ("tinyasr", "tinylid"):
            if refresh_speech_lock(pkg_dir, name, url, pins[name]["rev"]):
                changed = True

    if refresh_widget_lock(pkg_dir, src):
        set_hash(pkg, "widget", FAKE_HASH)
        ensure_output(pkg, "fixedOutputs.widgetHelperCargoDeps", "widget")
        changed = True
    else:
        # The lock may be current while its vendor hash still needs filling in.
        ensure_output(pkg, "fixedOutputs.widgetHelperCargoDeps", "widget")

    subprocess.run(["nixfmt", str(pkg)], check=True)
    if not changed:
        print(f"forkgram {app_version(read(pkg))}: nothing to update")
        return 0

    print(
        "\nPins updated. Still to do:\n"
        "  nix build .#forkgram .#forkgram_patched\n"
        "  rebase by-name/fo/forkgram_patched/*.patch if the build fails\n"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
