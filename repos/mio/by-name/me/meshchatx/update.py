#!/usr/bin/env python3
"""Update the MeshChatX package and all coupled pins.

The source lives in the canonical Reticulum repository, so the source hash is
obtained from the fetchrns fetcher by building it with a fake hash.  The same
method refreshes the pnpm dependency hash and the desktop Go module hash.  The
pinned Micron-Parser wasm files and the small PyPI overrides follow the new
source tree and its pyproject.toml.
"""

import argparse
import json
import os
import re
import subprocess
import sys
import urllib.request

REPO = subprocess.run(
    ["git", "rev-parse", "--show-toplevel"],
    check=True,
    text=True,
    capture_output=True,
).stdout.strip()
PKG = os.path.join(REPO, "by-name/me/meshchatx/package.nix")
DESKTOP_PKG = os.path.join(REPO, "by-name/me/meshchatx-desktop/package.nix")

SRC_HEADER = "  src = fetchrns {"
SRC_END = "\n  };"
PNPM_HEADER = "    pnpmDeps = fetchPnpmDeps {"
PNPM_END = "\n    };"

MICRON_WASM_HEADER = "  micronParserWasm = fetchurl {"
MICRON_EXEC_HEADER = "  micronParserWasmExec = fetchurl {"
FETCHURL_END = "\n  };"

CUSTOM_DEPS = ("landlockpy", "seccompy", "cborx")


def run(cmd, check=True):
    proc = subprocess.run(cmd, cwd=REPO, text=True, capture_output=True)
    if check and proc.returncode != 0:
        sys.stderr.write("command failed: " + " ".join(cmd) + "\n")
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        raise SystemExit(1)
    return proc


def http_json(url):
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "meshchatx-nix-update", "Accept": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=60) as response:
        return json.load(response)


def read_pkg():
    with open(PKG, encoding="utf-8") as f:
        return f.read()


def write_pkg(text):
    with open(PKG, "w", encoding="utf-8") as f:
        f.write(text)


def read_desktop_pkg():
    with open(DESKTOP_PKG, encoding="utf-8") as f:
        return f.read()


def write_desktop_pkg(text):
    with open(DESKTOP_PKG, "w", encoding="utf-8") as f:
        f.write(text)


def block_bounds(text, header, end_marker):
    start = text.index(header)
    end = text.index(end_marker, start) + len(end_marker)
    return start, end


def get_block_field(text, header, field, end_marker):
    start, end = block_bounds(text, header, end_marker)
    block = text[start:end]
    match = re.search(rf"(?m)^\s*{re.escape(field)} = ([^;]+);", block)
    if not match:
        raise SystemExit(f"field {field!r} not found in block {header!r}")
    return match.group(1).strip().strip('"')


def set_block_field(text, header, field, value, end_marker):
    start, end = block_bounds(text, header, end_marker)
    block = text[start:end]
    pattern = re.compile(rf"(?m)^(\s*{re.escape(field)} = )[^;]+;")
    new_block, count = pattern.subn(lambda m: m.group(1) + value + ";", block, count=1)
    if count != 1:
        raise SystemExit(f"field {field!r} not found in block {header!r}")
    return text[:start] + new_block + text[end:]


def get_system():
    return run(
        ["nix", "eval", "--impure", "--raw", "--expr", "builtins.currentSystem"]
    ).stdout.strip()


def parse_got_hash(output):
    matches = re.findall(r"got:\s+(sha256-[A-Za-z0-9+/=]+)", output)
    if not matches:
        sys.stderr.write(output[-8000:])
        raise SystemExit("could not find the reported output hash (got: sha256-...)")
    return matches[-1]


def to_sri_hash(h):
    if h.startswith("sha256-"):
        return h
    for cmd in (
        ["nix", "hash", "to-sri", "--type", "sha256", h],
        ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", h],
    ):
        proc = run(cmd, check=False)
        if proc.returncode == 0 and proc.stdout.strip():
            return proc.stdout.strip().splitlines()[-1]
    raise SystemExit(f"could not convert hash to SRI form: {h}")


def prefetch_file_hash(url):
    proc = run(["nix", "store", "prefetch-file", "--json", url])
    data = json.loads(proc.stdout)
    return to_sri_hash(data["hash"])


def latest_version():
    try:
        data = http_json(
            "https://api.github.com/repos/Quad4-Software/MeshChatX/releases/latest"
        )
        tag = data["tag_name"].removeprefix("v")
        if re.fullmatch(r"\d+(?:\.\d+)+", tag):
            return tag
    except Exception as exc:  # noqa: BLE001 - fall back to tags below
        print(f"warning: GitHub releases API failed: {exc}", file=sys.stderr)

    proc = run(
        [
            "git",
            "ls-remote",
            "--tags",
            "--refs",
            "https://github.com/Quad4-Software/MeshChatX.git",
        ]
    )
    versions = []
    for line in proc.stdout.splitlines():
        if "refs/tags/" not in line:
            continue
        tag = line.split("refs/tags/", 1)[1].removeprefix("v")
        if re.fullmatch(r"\d+(?:\.\d+)+", tag):
            versions.append(tag)
    if not versions:
        raise SystemExit("could not find any MeshChatX release tag")
    versions.sort(key=lambda v: tuple(int(x) for x in v.split(".")))
    return versions[-1]


def build_src():
    proc = run(
        [
            "nix",
            "build",
            "--impure",
            "--no-link",
            "--print-out-paths",
            f"{ATTR}.src",
        ]
    )
    paths = [
        line.strip()
        for line in proc.stdout.splitlines()
        if line.strip().startswith("/nix/store/")
    ]
    if not paths:
        raise SystemExit("nix build of meshchatx.src printed no store path")
    return paths[-1]


def refresh_src_hash(text):
    text = set_block_field(text, SRC_HEADER, "hash", "lib.fakeHash", SRC_END)
    write_pkg(text)
    proc = run(
        ["nix", "build", "--impure", "--no-link", f"{ATTR}.src"],
        check=False,
    )
    output = proc.stdout + proc.stderr
    if proc.returncode == 0:
        raise SystemExit("meshchatx.src unexpectedly built with lib.fakeHash")
    got = parse_got_hash(output)
    print(f"  source hash: {got}")
    text = set_block_field(text, SRC_HEADER, "hash", f'"{got}"', SRC_END)
    write_pkg(text)
    return text


def refresh_micron_pins(text, src_path):
    tag_path = os.path.join(src_path, "scripts/micron-parser-go-version.mjs")
    fetch_path = os.path.join(src_path, "scripts/fetch-micron-wasm.mjs")
    with open(tag_path, encoding="utf-8") as f:
        tag_text = f.read()
    tag_match = re.search(
        r"MICRON_PARSER_GO_RELEASE_TAG\s*=\s*\"([^\"]+)\"", tag_text
    )
    if not tag_match:
        raise SystemExit("could not find MICRON_PARSER_GO_RELEASE_TAG in source")
    tag = tag_match.group(1)

    with open(fetch_path, encoding="utf-8") as f:
        fetch_text = f.read()
    wasm_match = re.search(r"DEFAULT_WASM_URL\s*=\s*([`\"])(.*?)\1;", fetch_text)
    exec_match = re.search(
        r"DEFAULT_WASM_EXEC_URL\s*=\s*\"([^\"]+)\"", fetch_text
    )
    if not wasm_match or not exec_match:
        raise SystemExit("could not find Micron default wasm URLs in source")
    wasm_url = wasm_match.group(2).replace("${MICRON_PARSER_GO_RELEASE_TAG}", tag)
    exec_url = exec_match.group(1)

    for header, url in (
        (MICRON_WASM_HEADER, wasm_url),
        (MICRON_EXEC_HEADER, exec_url),
    ):
        current = get_block_field(text, header, "url", FETCHURL_END)
        if current != url:
            print(f"  updated url: {url}")
            new_hash = prefetch_file_hash(url)
            text = set_block_field(text, header, "url", f'"{url}"', FETCHURL_END)
            text = set_block_field(text, header, "hash", f'"{new_hash}"', FETCHURL_END)
            print(f"  updated hash: {new_hash}")
    return text


def refresh_pnpm_hash(text):
    text = set_block_field(text, PNPM_HEADER, "hash", "lib.fakeHash", PNPM_END)
    write_pkg(text)
    proc = run(
        ["nix", "build", "--impure", "--no-link", f"{ATTR}.pnpmDeps"],
        check=False,
    )
    output = proc.stdout + proc.stderr
    if proc.returncode == 0:
        raise SystemExit("meshchatx.pnpmDeps unexpectedly built with lib.fakeHash")
    got = parse_got_hash(output)
    print(f"  pnpm deps hash: {got}")
    text = set_block_field(text, PNPM_HEADER, "hash", f'"{got}"', PNPM_END)
    write_pkg(text)
    return text


def set_desktop_vendor_hash(text, value):
    pattern = re.compile(r"(?m)^(  vendorHash = )[^;]+;")
    new_text, count = pattern.subn(lambda m: m.group(1) + value + ";", text, count=1)
    if count != 1:
        raise SystemExit("vendorHash not found in the desktop package.nix")
    return new_text


def refresh_desktop_vendor_hash():
    text = read_desktop_pkg()
    write_desktop_pkg(set_desktop_vendor_hash(text, "lib.fakeHash"))
    proc = run(
        ["nix", "build", "--impure", "--no-link", f"{DESKTOP_ATTR}.goModules"],
        check=False,
    )
    output = proc.stdout + proc.stderr
    if proc.returncode == 0:
        raise SystemExit(
            "meshchatx-desktop.goModules unexpectedly built with lib.fakeHash"
        )
    got = parse_got_hash(output)
    print(f"  desktop Go module hash: {got}")
    write_desktop_pkg(set_desktop_vendor_hash(text, f'"{got}"'))


def version_key(version):
    return tuple(int(x) for x in re.findall(r"\d+", version))


def version_cmp(a, b):
    pa = [int(x) for x in re.findall(r"\d+", a)]
    pb = [int(x) for x in re.findall(r"\d+", b)]
    length = max(len(pa), len(pb))
    pa.extend([0] * (length - len(pa)))
    pb.extend([0] * (length - len(pb)))
    return (pa > pb) - (pa < pb)


def satisfies(version, spec):
    for raw in spec.split(","):
        part = raw.strip()
        if not part:
            continue
        match = re.match(r"(==|>=|<=|>|<)(.+)$", part)
        if not match:
            raise SystemExit(f"unsupported version specifier: {part!r}")
        op, bound = match.group(1), match.group(2).strip()
        cmp = version_cmp(version, bound)
        if op == "==" and cmp != 0:
            return False
        if op == ">=" and cmp < 0:
            return False
        if op == "<=" and cmp > 0:
            return False
        if op == ">" and cmp <= 0:
            return False
        if op == "<" and cmp >= 0:
            return False
    return True


def dependency_specs(src_path):
    with open(os.path.join(src_path, "pyproject.toml"), encoding="utf-8") as f:
        text = f.read()
    match = re.search(r"(?ms)^dependencies\s*=\s*\[(.*?)^\]", text)
    if not match:
        raise SystemExit("could not find dependencies in pyproject.toml")
    block = match.group(1)
    specs = {}
    for line in block.splitlines():
        item = re.search(r'"([^"]+)"', line)
        if not item:
            continue
        requirement = item.group(1)
        for name in CUSTOM_DEPS:
            if requirement == name or requirement.startswith(name + " ") or any(
                requirement.startswith(name + op) for op in "=<>!~"
            ):
                specs[name] = requirement[len(name) :].strip()
    missing = [name for name in CUSTOM_DEPS if name not in specs]
    if missing:
        raise SystemExit(
            "missing pinned dependencies in pyproject.toml: " + ", ".join(missing)
        )
    return specs


def pypi_sdist_url(name, version):
    data = http_json(f"https://pypi.org/pypi/{name}/{version}/json")
    for item in data.get("urls", []):
        if item.get("packagetype") == "sdist":
            return item["url"]
    raise SystemExit(f"no sdist found on PyPI for {name} {version}")


def refresh_python_pins(text, src_path):
    specs = dependency_specs(src_path)
    for name in CUSTOM_DEPS:
        header = f"      {name} = self.buildPythonPackage rec {{"
        end = "\n      };"
        current = get_block_field(text, header, "version", end)
        spec = specs[name]
        exact = None
        if spec.startswith("=="):
            exact = spec[2:].strip()

        desired = current
        if exact is not None:
            desired = exact
        elif not satisfies(current, spec):
            data = http_json(f"https://pypi.org/pypi/{name}/json")
            candidates = [
                v
                for v in data.get("releases", {})
                if re.match(r"^\d", v) and satisfies(v, spec)
            ]
            if not candidates:
                raise SystemExit(f"no PyPI release of {name} satisfies {spec!r}")
            candidates.sort(key=version_key)
            desired = candidates[-1]

        if desired != current:
            print(f"  {name}: {current} -> {desired}")
            url = pypi_sdist_url(name, desired)
            new_hash = prefetch_file_hash(url)
            text = set_block_field(text, header, "version", f'"{desired}"', end)
            text = set_block_field(text, header, "hash", f'"{new_hash}"', end)
    return text


def main():
    parser = argparse.ArgumentParser(description="Update the MeshChatX package")
    parser.add_argument("version", nargs="?", help="target version (default: latest)")
    parser.add_argument(
        "--force",
        action="store_true",
        help="refresh coupled pins even when the version is unchanged",
    )
    args = parser.parse_args()

    version = args.version.removeprefix("v") if args.version else latest_version()
    if not re.fullmatch(r"\d+(?:\.\d+)+", version):
        raise SystemExit(f"invalid version: {version}")

    global ATTR, DESKTOP_ATTR
    system = get_system()
    ATTR = f".#legacyPackages.{system}.meshchatx"
    DESKTOP_ATTR = f".#legacyPackages.{system}.meshchatx-desktop"

    original = read_pkg()
    desktop_original = read_desktop_pkg()
    version_match = re.search(r'(?m)^  version = "([^"]+)";', original)
    if not version_match:
        raise SystemExit("could not find version in package.nix")
    current = version_match.group(1)

    if version == current and not args.force:
        print(f"MeshChatX is already at {version}")
        return

    try:
        text = original
        if version != current:
            print(f"updating MeshChatX {current} -> {version}")
            text = re.sub(
                r'(?m)^  version = "[^"]+";',
                f'  version = "{version}";',
                text,
                count=1,
            )
            write_pkg(text)
            text = refresh_src_hash(text)
            src_path = build_src()
        else:
            print(f"MeshChatX {version}: refreshing coupled pins")
            src_path = build_src()

        text = refresh_micron_pins(text, src_path)
        text = refresh_python_pins(text, src_path)
        write_pkg(text)
        text = refresh_pnpm_hash(text)
        write_pkg(text)
        refresh_desktop_vendor_hash()
        print(f"MeshChatX is now at {version}")
    except BaseException:
        write_pkg(original)
        write_desktop_pkg(desktop_original)
        raise


if __name__ == "__main__":
    main()
