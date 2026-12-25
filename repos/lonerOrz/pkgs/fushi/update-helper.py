"""Helpers for pkgs/fushi/update.sh: lockfile parsing and Nix expression rewriting."""

import json
import re
import sys
from pathlib import Path


def read_text(path):
    return Path(path).read_text(encoding="utf-8")


def write_text(path, text):
    Path(path).write_text(text, encoding="utf-8")


def read_json(path):
    return json.loads(read_text(path))


def write_json(path, data):
    write_text(path, json.dumps(data, indent=2) + "\n")


def _replace_with(text, pattern, repl, what):
    new, count = re.subn(pattern, repl, text, count=1, flags=re.M)
    if count != 1:
        raise RuntimeError(f"expected one match for {what}")
    return new


def replace_sri_after(text, anchor, field, value):
    return _replace_with(
        text,
        rf'({re.escape(anchor)}\n\s*{field} = )"sha256-[^"]*"',
        lambda m: m.group(1) + f'"{value}"',
        f"{field} after {anchor!r}",
    )


def git_lock_info(lock):
    """Return git dependency names and their shared archive URL."""
    deps = {
        name: details["description"]
        for name, details in lock["packages"].items()
        if details["source"] == "git"
    }
    if not deps:
        raise RuntimeError("no git dependencies in pubspec.lock")
    revs = {d["resolved-ref"] for d in deps.values()}
    urls = {d["url"].removesuffix(".git").rstrip("/") for d in deps.values()}
    if len(revs) != 1 or len(urls) != 1:
        raise RuntimeError(f"git dependencies diverged: revs={revs}, urls={urls}")
    return list(deps), f"{urls.pop()}/archive/{revs.pop()}.tar.gz"


def cargo_git_rev(cargo_lock, crate):
    for block in cargo_lock.split("\n\n"):
        if re.search(rf'^name = "{re.escape(crate)}"$', block, flags=re.M):
            match = re.search(
                r'^source = "git\+[^"?]*\?rev=([0-9a-f]+)', block, flags=re.M
            )
            if match:
                return match.group(1)
    raise RuntimeError(f"no git rev found for Cargo crate {crate!r}")


def hosted_patch_dirs(hosted_dir, lock):
    """Map default.nix patch-overlay patterns to locked ci/patches dir names."""
    overlays = {
        "archive": r'(archive = patchOverlay \(hostedPatch ")[^"]*("\);)',
        "dartssh2": r'(dartssh2 = patchOverlay \(hostedPatch ")[^"]*("\);)',
        "gamepads_linux": r'(gamepads_linux = patchOverlay \(hostedPatch ")[^"]*("\);)',
        "pdfrx_engine": r'(pdfrx_engine = patchOverlay \(hostedPatch ")[^"]*("\);)',
        "file_picker": r'(file_picker = patchOverlay \(hostedPatch ")[^"]*("\);)',
        "media_kit": r'(mediaKitPatch = hostedPatch ")[^"]*(";)',
    }
    result = {}
    for pkg, pattern in overlays.items():
        version = lock["packages"][pkg]["version"]
        expected = f"{pkg}-{version}"
        if not (Path(hosted_dir) / expected).is_dir():
            raise RuntimeError(f"missing patch directory ci/patches/hosted/{expected}")
        result[pattern] = expected
    return result


def main(command, *args):
    if command == "version":
        text = read_text(args[0])
        print(re.search(r'^  version = "([^"]*)"', text, flags=re.M).group(1))
    elif command == "release":
        default_nix, new_version, src_sri, license_sri, terms_sri, lock_sri = args
        text = read_text(default_nix)
        text = _replace_with(
            text,
            r'^(  version = )"[^"]*"',
            lambda m: m.group(1) + f'"{new_version}"',
            "version",
        )
        text = replace_sri_after(text, '    tag = "v${version}";', "hash", src_sri)
        text = replace_sri_after(
            text, '    url = "${licenseUrl}/LICENSE";', "hash", license_sri
        )
        text = replace_sri_after(
            text, '    url = "${licenseUrl}/ADDITIONAL_TERMS.md";', "hash", terms_sri
        )
        text = replace_sri_after(
            text, '    url = "${licenseUrl}/pubspec.lock";', "sha256", lock_sri
        )
        write_text(default_nix, text)
    elif command == "git-hashes":
        git_hashes, sri = args
        data = read_json(git_hashes)
        write_json(git_hashes, {name: sri for name in data})
    elif command == "git-url":
        lock_path, git_hashes, url_path = args
        names, url = git_lock_info(read_json(lock_path))
        write_json(git_hashes, {name: None for name in names})
        write_text(url_path, url + "\n")
    elif command == "webrtc-version":
        default_nix, version = args
        text = read_text(default_nix)
        write_text(
            default_nix,
            _replace_with(
                text,
                r'(version = )"libwebrtc\.[^"]*"',
                lambda m: m.group(1) + f'"{version}"',
                "libwebrtc version",
            ),
        )
    elif command == "webrtc-hashes":
        default_nix, x64, arm64 = args
        text = read_text(default_nix)
        for key, value in (("linux-x64", x64), ("linux-arm64", arm64)):
            text = _replace_with(
                text,
                rf'(^          {key} = )"sha256-[^"]*"',
                lambda m, v=value: m.group(1) + f'"{v}"',
                f"libwebrtc hash {key}",
            )
        write_text(default_nix, text)
    elif command == "cargo-revs":
        lock = read_text(args[0])
        print(
            "\n".join(
                cargo_git_rev(lock, crate) for crate in ("rav1d", "fushi_asr_cue_post")
            )
        )
    elif command == "cargo-hashes":
        default_nix, rav1d, cue = args
        text = read_text(default_nix)
        for key, value in (("rav1d-1.1.0", rav1d), ("fushi_asr_cue_post-0.1.0", cue)):
            text = _replace_with(
                text,
                rf'(^          "{re.escape(key)}" = )"sha256-[^"]*"',
                lambda m, v=value: m.group(1) + f'"{v}"',
                f"outputHash {key}",
            )
        write_text(default_nix, text)
    elif command == "patch-overlays":
        default_nix, hosted_dir, lock_path = args
        text = read_text(default_nix)
        for pattern, dirname in hosted_patch_dirs(
            hosted_dir, read_json(lock_path)
        ).items():
            text = _replace_with(
                text,
                pattern,
                lambda m, d=dirname: m.group(1) + d + m.group(2),
                f"patch overlay {dirname}",
            )
        write_text(default_nix, text)
    else:
        raise RuntimeError(f"unknown command {command!r}")


if __name__ == "__main__":
    main(*sys.argv[1:])
