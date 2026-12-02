#!/usr/bin/env python3
"""Update Project Dodo's source and the versions its CMake config fetches."""

import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
PACKAGE = ROOT / "by-name/pr/projectdodo/package.nix"
REPO = "https://github.com/Nycolazs/ProjectDodo.git"


def run(*args, capture=True):
    result = subprocess.run(args, check=True, text=True, capture_output=capture)
    return result.stdout.strip() if capture else ""


def sri_for_url(url):
    nix32 = run("nix-prefetch-url", "--unpack", url).splitlines()[0]
    return run("nix", "hash", "convert", "--hash-algo", "sha256", "--from", "nix32", nix32)


def replace_once(text, pattern, replacement, label):
    result, count = re.subn(pattern, replacement, text, count=1, flags=re.MULTILINE | re.DOTALL)
    if count != 1:
        raise SystemExit(f"update-projectdodo: could not update {label}")
    return result


def replace_block(text, start, end, changes, label):
    match = re.search(start + r".*?" + end, text, re.DOTALL)
    if not match:
        raise SystemExit(f"update-projectdodo: could not find {label} block")
    block = match.group(0)
    for pattern, replacement, field in changes:
        block = replace_once(block, pattern, replacement, f"{label} {field}")
    return text[: match.start()] + block + text[match.end() :]


def main():
    tags = run("git", "ls-remote", "--tags", "--refs", REPO).splitlines()
    versions = []
    for line in tags:
        ref = line.split("\t", 1)[1].removeprefix("refs/tags/")
        match = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)", ref)
        if match:
            versions.append((tuple(map(int, match.groups())), ".".join(match.groups())))
    if not versions:
        raise SystemExit("update-projectdodo: no stable semantic version tags found")
    base_version = max(versions)[1]

    with tempfile.TemporaryDirectory(prefix="projectdodo-update-") as temporary:
        run("git", "init", "-q", temporary)
        run("git", "-C", temporary, "remote", "add", "origin", REPO)
        run("git", "-C", temporary, "fetch", "-q", "--depth=1", "origin", "HEAD")
        rev = run("git", "-C", temporary, "rev-parse", "FETCH_HEAD")
        date = run("git", "-C", temporary, "show", "-s", "--format=%cs", "FETCH_HEAD")
        source_url = f"https://github.com/Nycolazs/ProjectDodo/archive/{rev}.tar.gz"
        source_hash = sri_for_url(source_url)
        source = Path(temporary)
        run("git", "-C", temporary, "checkout", "-q", "FETCH_HEAD")

        setup = (source / "tools/setup_acnh.py").read_text()
        imgui_version = re.search(r'^IMGUI = "([^"]+)"', setup, re.MULTILINE).group(1)
        imgui_hash = sri_for_url(
            f"https://github.com/ocornut/imgui/archive/refs/tags/v{imgui_version}.tar.gz"
        )

        cmake = (source / "CMakeLists.txt").read_text()
        mbedtls_url = re.search(r"URL (https://github.com/Mbed-TLS/mbedtls/releases/download/[^\s]+)", cmake).group(1)
        mbedtls_hash = sri_for_url(mbedtls_url)
        zstd_url = re.search(r"URL (https://github.com/facebook/zstd/releases/download/[^\s]+)", cmake).group(1)
        zstd_hash = sri_for_url(zstd_url)
        spirv_tag = re.search(r"GIT_TAG (vulkan-sdk-[^\s]+)", cmake).group(1)
        spirv_hash = sri_for_url(
            f"https://github.com/KhronosGroup/SPIRV-Cross/archive/refs/tags/{spirv_tag}.tar.gz"
        )

    text = PACKAGE.read_text()
    text = replace_once(text, r'version = "[^"]+";', f'version = "{base_version}-unstable-{date}";', "version")
    text = replace_once(text, r'rev = "[0-9a-f]{40}";', f'rev = "{rev}";', "source revision")
    text = replace_block(
        text,
        r"src = fetchFromGitHub \{",
        r"\n  };",
        [(r'hash = "[^"]+";', f'hash = "{source_hash}";', "source hash")],
        "source",
    )
    text = replace_block(
        text,
        r"imgui = fetchFromGitHub \{",
        r"\n  };",
        [
            (r'tag = "[^"]+";', f'tag = "v{imgui_version}";', "version"),
            (r'hash = "[^"]+";', f'hash = "{imgui_hash}";', "hash"),
        ],
        "imgui",
    )
    text = replace_block(
        text,
        r"mbedtls = fetchzip \{",
        r"\n  };",
        [
            (r'url = "[^"]+";', f'url = "{mbedtls_url}";', "URL"),
            (r'hash = "[^"]+";', f'hash = "{mbedtls_hash}";', "hash"),
        ],
        "mbedtls",
    )
    text = replace_block(
        text,
        r"zstd = fetchzip \{",
        r"\n  };",
        [
            (r'url = "[^"]+";', f'url = "{zstd_url}";', "URL"),
            (r'hash = "[^"]+";', f'hash = "{zstd_hash}";', "hash"),
        ],
        "zstd",
    )
    text = replace_block(
        text,
        r"spirv-cross = fetchFromGitHub \{",
        r"\n  };",
        [
            (r'tag = "[^"]+";', f'tag = "{spirv_tag}";', "tag"),
            (r'hash = "[^"]+";', f'hash = "{spirv_hash}";', "hash"),
        ],
        "SPIRV-Cross",
    )
    PACKAGE.write_text(text)
    run("nixfmt", str(PACKAGE), capture=False)
    print(f"update-projectdodo: {base_version}-unstable-{date} ({rev[:12]})")


if __name__ == "__main__":
    main()
