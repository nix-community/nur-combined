import json
import re
import subprocess
import tomllib
from datetime import datetime
from pathlib import Path


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def replace(text, pattern, value):
    updated, count = re.subn(pattern, lambda match: match[1] + value + match[2], text)
    if count != 1:
        raise RuntimeError(f"Expected one match for {pattern}, got {count}")
    return updated


def prefetch(owner, repo, rev):
    url = f"https://codeload.github.com/{owner}/{repo}/tar.gz/{rev}"
    return json.loads(run("nix", "store", "prefetch-file", "--unpack", "--json", url))


def cargo_hash(package, attr, name):
    pattern = rf'(?ms)(pname = "nxrs-{name}";(?:(?!pname = ).)*?cargoHash = )(?:"[^"]+"|lib\.fakeHash)(;)$'
    package.write_text(replace(package.read_text(), pattern, "lib.fakeHash"))
    result = subprocess.run(
        ["nix", "build", "--no-link", f"{attr}.cargoDeps"],
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    found = re.search(r"got:\s+(sha256-\S+)", result.stdout)
    if not found:
        raise RuntimeError(result.stdout)
    package.write_text(replace(package.read_text(), pattern, f'"{found[1]}"'))


def main():
    root = Path(run("git", "rev-parse", "--show-toplevel"))
    directory = root / "by-name/nx/nxrs"
    package = directory / "package.nix"
    shaders = directory / "shaders.nix"
    nuget = directory / "nuget-deps.json"
    attr = f"{root}#legacyPackages.x86_64-linux.nxrs"
    remote = "https://github.com/ChrisColeTech/nxrs"
    release_url = run(
        "curl", "-fsSL", "--max-time", "45", "-o", "/dev/null",
        "-w", "%{url_effective}", f"{remote}/releases/latest",
    )
    tag = release_url.rsplit("/", 1)[-1]
    match = re.fullmatch(r"build-(\d{8})-([a-f0-9]+)", tag)
    if not match:
        raise RuntimeError(f"Unexpected upstream release tag: {tag}")

    ref = f"refs/tags/{tag}"
    refs = {
        name: commit for commit, name in (
            line.split() for line in run("git", "ls-remote", remote, ref, f"{ref}^{{}}").splitlines()
        )
    }
    rev = refs.get(f"{ref}^{{}}", refs.get(ref, ""))
    if not rev.startswith(match[2]):
        raise RuntimeError(f"Release tag {tag} does not match its Git revision: {rev}")
    old_package = package.read_text()
    if f'rev = "{rev}";' in old_package:
        print(f"nxrs is already at {tag} ({rev})")
        return

    source = prefetch("ChrisColeTech", "nxrs", rev)
    tree = Path(source["storePath"])
    launcher = tomllib.loads((tree / "src/launcher/Cargo.toml").read_text())
    date = datetime.strptime(match[1], "%Y%m%d").date().isoformat()
    version = f'{launcher["package"]["version"]}-unstable-{date}'
    workflow = (tree / ".github/workflows/release.yml").read_text()
    native_rev = re.search(r"NXNATIVE_XLATE: '([a-f0-9]{40})'", workflow)[1]
    shader_sha = re.search(r"XLATE_SHA: '([a-f0-9]+)'", workflow)[1]
    native = prefetch("seedds", "nxnative", native_rev)

    original = {path: path.read_text() for path in (package, shaders, nuget)}
    try:
        updated = replace(old_package, r'(version = ")[^"]+(")', version)
        updated = replace(updated, r'(rev = ")[^"]+(")', rev)
        package.write_text(replace(updated, r'(hash = ")[^"]+(")', source["hash"]))

        updated = replace(original[shaders], r'(rev = ")[^"]+(")', native_rev)
        updated = replace(updated, r'(hash = ")[^"]+(")', native["hash"])
        shaders.write_text(replace(updated, r'(--source-sha\)" = )[a-f0-9]+(\n)', shader_sha))

        cargo_hash(package, f"{attr}.engine", "engine")
        cargo_hash(package, f"{attr}.launcher", "launcher")
        fetch_deps = run(
            "nix", "build", "--no-link", "--print-out-paths", f"{attr}.shaderTranslator.fetch-deps"
        )
        subprocess.run([fetch_deps, nuget], check=True)
    except BaseException:
        for path, contents in original.items():
            path.write_text(contents)
        raise


if __name__ == "__main__":
    main()
