import json
from pathlib import Path
import re
import shutil
import subprocess
import tarfile


def command(*args, encoding=None):
    return subprocess.check_output(args, text=True, encoding=encoding, timeout=30)


def license_file(name):
    return re.match(r"(?:licen[cs]e|copying|copyright|notice)(?:$|[._-])", name, re.I) is not None or name in {
        "README.ijg",
        "RUNTIME.LIBRARY.EXCEPTION",
    }


def copy_notices(destination, files):
    files = sorted({file for file in files if file.is_file()})
    if not files:
        raise ValueError(f"missing license files for {destination.name}")
    destination.mkdir(parents=True, exist_ok=True)
    for file in files:
        target = destination / file.name
        if target.is_file() and target.read_bytes() != file.read_bytes():
            raise ValueError(f"conflicting license files for {target}")
        shutil.copyfile(file, target)


def debian_notices(library, licenses):
    library = library.resolve(strict=True)
    paths = [library]
    if library.is_relative_to("/usr/lib"):
        paths.append(Path("/") / library.relative_to("/usr"))
    for path in paths:
        result = subprocess.run(["dpkg-query", "-S", path], capture_output=True, text=True, timeout=30)
        for line in result.stdout.splitlines():
            owner, _, owned = line.rpartition(": ")
            if owned == str(path):
                package = owner.split(":", 1)[0]
                notice = Path("/usr/share/doc") / package / "copyright"
                references = re.findall(r"/usr/share/common-licenses/[\w.+-]+", notice.read_text(errors="replace"))
                copy_notices(licenses / package, [notice, *map(Path, references)])
                return
    raise ValueError(f"no Debian package owns {library}")


def arch_notices(library, licenses):
    package = command("pacman", "-Qqo", library.resolve(strict=True)).strip()
    files = [
        Path(entry)
        for entry in command("pacman", "-Qlq", package).splitlines()
        if entry.startswith("/usr/share/licenses/")
        or (entry.startswith("/usr/share/doc/") and license_file(Path(entry).name))
    ]
    if package in {"libgcc", "libstdc++"}:
        files.append(Path("/usr/share/licenses/spdx/GPL-3.0-only.txt"))
    if package == "lz4" and not files:
        header = Path("/usr/include/lz4.h").read_text()
        license_text, end, _ = header.partition("*/")
        if not end or "Copyright" not in license_text or "Redistribution" not in license_text:
            raise ValueError("missing LZ4 license in lz4.h")
        destination = licenses / package
        destination.mkdir(parents=True, exist_ok=True)
        (destination / "LICENSE").write_text(license_text + end + "\n")
        return
    copy_notices(licenses / package, files)


def linux_notices(library, licenses):
    if Path("/etc/arch-release").is_file():
        arch_notices(library, licenses)
    else:
        debian_notices(library, licenses)


def brew_notices(library, cellar, licenses):
    formula, version, *_ = library.relative_to(cellar).parts
    keg = cellar / formula / version
    destination = licenses / formula
    if destination.exists():
        return

    files = [
        file
        for directory in (keg, keg / "share" / "doc", keg / "share" / "licenses")
        for file in (directory.iterdir() if directory == keg else directory.rglob("*"))
        if file.is_file() and (directory.name == "licenses" or license_file(file.name))
    ]
    if files:
        copy_notices(destination, files)
        return

    info, = json.loads(command("brew", "info", "--json=v2", "--formula", formula))["formulae"]
    stable = info["versions"]["stable"]
    current_version = f"{stable}_{info['revision']}" if info["revision"] else stable
    if version != current_version:
        raise ValueError(f"cannot locate sources for Homebrew {formula} {version}")
    subprocess.run(
        ["brew", "fetch", "--build-from-source", "--formula", formula],
        check=True, stdout=subprocess.PIPE, timeout=180,
    )
    archive = Path(command("brew", "--cache", "--build-from-source", "--formula", formula).strip())
    with tarfile.open(archive, "r:*") as source:
        for member in source:
            path = Path(member.name)
            if member.isfile() and len(path.parts) == 2 and license_file(path.name):
                destination.mkdir(parents=True, exist_ok=True)
                with source.extractfile(member) as original, (destination / path.name).open("wb") as copy:
                    shutil.copyfileobj(original, copy)
    if not destination.exists():
        raise ValueError(f"missing license files in Homebrew {formula} {version} sources")


def vcpkg_notices(prefix, dlls, licenses):
    triplet = prefix.name
    files = {f"{triplet}/bin/{dll.name}".casefold() for dll in dlls}
    manifests = (prefix.parent / "vcpkg" / "info").glob(f"*_{triplet}.list")
    missing = files.copy()
    for manifest in sorted(manifests):
        installed = {line.strip().casefold() for line in manifest.read_text(encoding="utf-8-sig").splitlines()}
        owned = files & installed
        if not owned:
            continue
        copyright_path = re.compile(rf"{re.escape(triplet.casefold())}/share/([^/]+)/copyright")
        packages = {match[1] for file in installed if (match := copyright_path.fullmatch(file))}
        if len(packages) != 1:
            raise ValueError(f"missing package copyright in {manifest.name}")
        package, = packages
        copy_notices(licenses / package, [prefix / "share" / package / "copyright"])
        missing -= owned
    if missing:
        raise ValueError(f"missing vcpkg ownership for {', '.join(sorted(missing))}")


def go_notices(project, licenses):
    stream = command("go", "-C", project, "list", "-deps", "-json", "./cmd/unpaxer-bridge", encoding="utf-8")
    decoder = json.JSONDecoder()
    modules = {}
    while stream.strip():
        package, end = decoder.raw_decode(stream.lstrip())
        stream = stream.lstrip()[end:]
        module = package.get("Module", {})
        if module and not module.get("Main"):
            module = module.get("Replace", module)
            modules[module["Path"]] = Path(module["Dir"])
    for name, directory in modules.items():
        files = [file for file in directory.iterdir() if license_file(file.name)]
        copy_notices(licenses / "go" / name, files)
    goroot = Path(command("go", "-C", project, "env", "GOROOT", encoding="utf-8").strip())
    runtime_license = goroot / "LICENSE"
    if not runtime_license.is_file():
        runtime_license = project / "packaging" / "licenses" / "go" / "LICENSE"
    copy_notices(licenses / "go" / "runtime", [runtime_license, goroot / "PATENTS"])
