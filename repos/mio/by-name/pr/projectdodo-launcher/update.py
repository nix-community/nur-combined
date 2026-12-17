#!/usr/bin/env python3
"""Update Project Dodo to its latest release and refresh every pin it carries.

The source is the newest stable release tag (not branch HEAD), so a release
body arrives before the next tag and never turns an install into a moving
target. The pins mirror that tag's tree: tools/setup_acnh.py's IMGUI, RYUBING,
capstone and VK_HEADERS, tools/fetch_zig.py's zig archives (whose SHA-256s
ziglang.org publishes there), and its CMakeLists' FetchContent URLs. A pin whose
upstream value did not move is left alone, so re-running is a no-op.
"""

import base64
import re
import subprocess
import tempfile
from pathlib import Path

# The script runs from the repository (it is a single file in the store, so its
# own path tells nothing about the checkout).
ROOT = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
PACKAGE = ROOT / "by-name/pr/projectdodo-launcher/package.nix"
REPO = "https://github.com/Nycolazs/ProjectDodo.git"
RYUBING_REPO = "https://git.ryujinx.app/projects/Ryubing.git"

# fetch_zig.py's hosts (Nix system, the archive's name, its extension).
ZIG_ARCHIVES = [
    ("x86_64-linux", "x86_64-linux", "tar.xz"),
    ("aarch64-linux", "aarch64-linux", "tar.xz"),
    ("x86_64-windows", "x86_64-windows", "zip"),
    ("aarch64-darwin", "aarch64-macos", "tar.xz"),
]


def run(*args, capture=True):
    result = subprocess.run(args, check=True, text=True, capture_output=capture)
    return result.stdout.strip() if capture else ""


def sri_for_url(url):
    nix32 = run("nix-prefetch-url", "--unpack", url).splitlines()[0]
    return run("nix", "hash", "convert", "--hash-algo", "sha256", "--from", "nix32", nix32)


def sri_from_hex(digest):
    return "sha256-" + base64.b64encode(bytes.fromhex(digest)).decode()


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


def find(pattern, text, label):
    match = re.search(pattern, text, re.MULTILINE | re.DOTALL)
    if not match:
        raise SystemExit(f"update-projectdodo: could not read the current {label}")
    return match.group(1)


def zig_block(version, shas):
    lines = ["  zigArchives = {"]
    for system, host, extension in ZIG_ARCHIVES:
        lines += [
            f"    {system} = {{",
            f'      url = "https://ziglang.org/download/{version}/zig-{host}-{version}.{extension}";',
            f'      hash = "{sri_from_hex(shas[host])}";',
            "    };",
        ]
    return "\n".join(lines + ["  };"])


def ryubing_revision(prefix, current):
    """The full revision setup_acnh.py's RYUBING abbreviates."""
    if current.startswith(prefix):
        return current
    for line in run("git", "ls-remote", RYUBING_REPO).splitlines():
        revision = line.split("\t", 1)[0]
        if revision.startswith(prefix):
            return revision
    raise SystemExit(f"update-projectdodo: no Ryubing revision starts with {prefix}")


def main():
    tags = run("git", "ls-remote", "--tags", "--refs", REPO).splitlines()
    versions = []
    for line in tags:
        ref = line.split("\t", 1)[1].removeprefix("refs/tags/")
        match = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)", ref)
        if match:
            versions.append((tuple(map(int, match.groups())), ref, ".".join(match.groups())))
    if not versions:
        raise SystemExit("update-projectdodo: no stable semantic version tags found")
    _, release_tag, base_version = max(versions)

    text = PACKAGE.read_text()
    current = {
        "capstone": find(r'capstoneLib = capstone\.overrideAttrs \(old: \{.*?version = "([^"]+)";', text, "capstone"),
        "vulkan": find(r'vulkanHeaders = fetchFromGitHub \{.*?tag = "v?([^"]+)";', text, "Vulkan-Headers"),
        "zig": find(r'"https://ziglang\.org/download/([^/]+)/', text, "zig"),
        "ryubing": find(r"projects/Ryubing/archive/([0-9a-f]+)\.tar\.gz", text, "Ryubing"),
        "luau_url": find(r'luau = fetchzip \{.*?url = "([^"]+)";', text, "Luau"),
    }

    with tempfile.TemporaryDirectory(prefix="projectdodo-update-") as temporary:
        run("git", "init", "-q", temporary)
        run("git", "-C", temporary, "remote", "add", "origin", REPO)
        # The release tag itself, peeled to its commit (tags may be annotated).
        run("git", "-C", temporary, "fetch", "-q", "--depth=1", "origin", "refs/tags/" + release_tag)
        rev = run("git", "-C", temporary, "rev-parse", "FETCH_HEAD^{commit}")
        source_hash = sri_for_url(f"https://github.com/Nycolazs/ProjectDodo/archive/{rev}.tar.gz")
        source = Path(temporary)
        run("git", "-C", temporary, "checkout", "-q", "--detach", rev)

        setup = (source / "tools/setup_acnh.py").read_text()
        imgui_version = re.search(r'^IMGUI = "([^"]+)"', setup, re.MULTILINE).group(1)
        imgui_hash = sri_for_url(f"https://github.com/ocornut/imgui/archive/refs/tags/v{imgui_version}.tar.gz")
        capstone = re.search(r"capstone==([0-9.]+)", setup).group(1)
        vk_headers = re.search(r'^VK_HEADERS = "([^"]+)"', setup, re.MULTILINE).group(1)
        ryubing = ryubing_revision(
            re.search(r'^RYUBING = "([0-9a-f]+)"', setup, re.MULTILINE).group(1), current["ryubing"]
        )

        zig_py = (source / "tools/fetch_zig.py").read_text()
        zig_version = re.search(r'^VERSION = "([^"]+)"', zig_py, re.MULTILINE).group(1)
        zig_shas = dict(re.findall(r'"([a-z0-9_]+)": "([0-9a-f]{64})"', zig_py))

        cmake = (source / "CMakeLists.txt").read_text()
        mbedtls_url = re.search(r"URL (https://github.com/Mbed-TLS/mbedtls/releases/download/[^\s]+)", cmake).group(1)
        mbedtls_hash = sri_for_url(mbedtls_url)
        zstd_url = re.search(r"URL (https://github.com/facebook/zstd/releases/download/[^\s]+)", cmake).group(1)
        zstd_hash = sri_for_url(zstd_url)
        modkit_cmake = (source / "modkit/CMakeLists.txt").read_text()
        luau_url = re.search(r"URL (https://github.com/luau-lang/luau/archive/[^\s]+)", modkit_cmake).group(1)
        luau_hash = (
            find(r'luau = fetchzip \{.*?hash = "([^"]+)";', text, "Luau")
            if luau_url == current["luau_url"]
            else sri_for_url(luau_url)
        )
        spirv_tag = re.search(r"GIT_TAG (vulkan-sdk-[^\s]+)", cmake).group(1)
        spirv_hash = sri_for_url(
            f"https://github.com/KhronosGroup/SPIRV-Cross/archive/refs/tags/{spirv_tag}.tar.gz"
        )
        # Only fetched when the pin it belongs to actually moved.
        capstone_hash = (
            find(r'capstoneLib = capstone\.overrideAttrs \(old: \{.*?hash = "([^"]+)";', text, "capstone")
            if capstone == current["capstone"]
            else sri_for_url(f"https://github.com/capstone-engine/capstone/archive/refs/tags/{capstone}.tar.gz")
        )
        vk_hash = (
            find(r'vulkanHeaders = fetchFromGitHub \{.*?hash = "([^"]+)";', text, "Vulkan-Headers")
            if vk_headers == current["vulkan"]
            else sri_for_url(f"https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v{vk_headers}.tar.gz")
        )
        ryubing_hash = (
            find(r'ryubing = fetchzip \{.*?hash = "([^"]+)";', text, "Ryubing")
            if ryubing == current["ryubing"]
            else sri_for_url(f"https://git.ryujinx.app/projects/Ryubing/archive/{ryubing}.tar.gz")
        )

    text = replace_once(text, r'  version = "[^"]+";', f'  version = "{base_version}";', "version")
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
        r"luau = fetchzip \{",
        r"\n  };",
        [
            (r'url = "[^"]+";', f'url = "{luau_url}";', "URL"),
            (r'hash = "[^"]+";', f'hash = "{luau_hash}";', "hash"),
        ],
        "luau",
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
    text = replace_block(
        text,
        r"capstoneLib = capstone\.overrideAttrs \(old: \{",
        r"\n  \}\);",
        [
            (r'version = "[^"]+";', f'version = "{capstone}";', "version"),
            (r'tag = "[^"]+";', f'tag = "{capstone}";', "tag"),
            (r'hash = "[^"]+";', f'hash = "{capstone_hash}";', "hash"),
        ],
        "capstone",
    )
    text = replace_block(
        text,
        r"vulkanHeaders = fetchFromGitHub \{",
        r"\n  };",
        [
            (r'tag = "[^"]+";', f'tag = "v{vk_headers}";', "tag"),
            (r'hash = "[^"]+";', f'hash = "{vk_hash}";', "hash"),
        ],
        "Vulkan-Headers",
    )
    text = replace_block(
        text,
        r"ryubing = fetchzip \{",
        r"\n  };",
        [
            (r"archive/[0-9a-f]+\.tar\.gz", f"archive/{ryubing}.tar.gz", "revision"),
            (r'hash = "[^"]+";', f'hash = "{ryubing_hash}";', "hash"),
        ],
        "Ryubing",
    )
    if zig_version != current["zig"]:
        match = re.search(r"  zigArchives = \{.*?\n  \};", text, re.DOTALL)
        if not match:
            raise SystemExit("update-projectdodo: could not find zig archives block")
        text = text[: match.start()] + zig_block(zig_version, zig_shas) + text[match.end() :]
    PACKAGE.write_text(text)
    run("nixfmt", str(PACKAGE), capture=False)
    print(f"update-projectdodo: {base_version} ({release_tag}, {rev[:12]})")


if __name__ == "__main__":
    main()
