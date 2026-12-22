import argparse
import os
from pathlib import Path
import re
import shutil
import sys
from tempfile import TemporaryDirectory

from release_licenses import brew_notices, command, go_notices, linux_notices, vcpkg_notices


def linux(binary, libraries, licenses):
    system = re.compile(r"(?:ld-linux-x86-64|lib(?:c|m|dl|rt|pthread|resolv|util|anl))\.so\.\d+")
    for line in command("ldd", binary).splitlines():
        if "=> not found" in line:
            raise ValueError(f"missing build dependency {line.strip()}")
        fields = line.split()
        if len(fields) >= 3 and fields[1] == "=>" and not system.fullmatch(Path(fields[0]).name):
            library = Path(fields[2])
            linux_notices(library, licenses)
            shutil.copy2(library, libraries / fields[0])
    command("patchelf", "--set-rpath", "$ORIGIN/lib", binary)
    for library in libraries.iterdir():
        command("patchelf", "--set-rpath", "$ORIGIN", library)
    for line in command("ldd", binary).splitlines():
        fields = line.split()
        if len(fields) >= 3 and fields[1] == "=>" and not system.fullmatch(Path(fields[0]).name):
            if Path(fields[2]).parent != libraries:
                raise ValueError(f"dependency outside the package {line.strip()}")


def macos(binary, libraries, licenses):
    brew_lib = Path(command("brew", "--prefix").strip()) / "lib"
    cellar = Path(command("brew", "--cellar").strip()).resolve(strict=True)
    install_name_tool = Path(command("brew", "--prefix", "llvm@18").strip()) / "bin" / "llvm-install-name-tool"
    pending = [(binary, binary)]
    copied = {}
    for source, target in pending:
        dependencies = [line.strip().split(" (compatibility version", 1)[0]
                        for line in command("otool", "-L", source).splitlines()[1:] if line.strip()]
        changes = []
        if target != binary:
            dependencies = dependencies[1:]
            changes.extend(("-id", f"@loader_path/{target.name}"))
        for dependency in dependencies:
            if dependency.startswith(("/System/Library/", "/usr/lib/")):
                continue
            name = Path(dependency).name
            if dependency.startswith("@loader_path/"):
                library = source.parent / dependency.removeprefix("@loader_path/")
            elif dependency.startswith("@rpath/"):
                library = brew_lib / dependency.removeprefix("@rpath/")
            else:
                library = Path(dependency)
            library = library.resolve(strict=True)
            if name in copied and copied[name] != library:
                raise ValueError(f"conflicting libraries named {name}")
            if name not in copied:
                bundled = libraries / name
                brew_notices(library, cellar, licenses)
                shutil.copy2(library, bundled)
                bundled.chmod(0o755)
                copied[name] = library
                pending.append((library, bundled))
            prefix = "@loader_path/lib/" if target == binary else "@loader_path/"
            changes.extend(("-change", dependency, prefix + name))
        if changes:
            command(install_name_tool, *changes, target)
    for _, target in reversed(pending):
        command("codesign", "--force", "--sign", "-", target)
        command("codesign", "--verify", "--strict", target)


def windows(libraries, licenses):
    prefix = Path(os.environ["UNPAXER_LIBARCHIVE_DIR"])
    dlls = list((prefix / "bin").glob("*.dll"))
    if not dlls:
        raise ValueError(f"missing Windows libraries in {prefix / 'bin'}")
    vcpkg_notices(prefix, dlls, licenses)
    for dll in dlls:
        shutil.copy2(dll, libraries / dll.name)
    installer = Path(os.environ["ProgramFiles(x86)"]) / "Microsoft Visual Studio" / "Installer"
    visual_studio = Path(command(installer / "vswhere.exe", "-latest", "-products", "*",
                                 "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
                                 "-property", "installationPath").strip())
    redists = (visual_studio / "VC" / "Redist" / "MSVC").glob("*/x64/Microsoft.VC*.CRT")
    latest = max(redists, key=lambda path: tuple(map(int, path.parents[1].name.split("."))))
    for dll in latest.glob("*.dll"):
        shutil.copy2(dll, libraries / dll.name)
    runtime = licenses / "msvc-runtime"
    runtime.mkdir()
    (runtime / "NOTICE").write_text(
        "Microsoft Visual C++ runtime redistributable\n"
        "https://learn.microsoft.com/cpp/windows/redistributing-visual-cpp-files\n",
        encoding="utf-8",
    )


def package(binary, destination, bridge=None, visual=None):
    binary = binary.resolve()
    version = command(binary, "--version").strip().removeprefix("unpaxer ")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError(f"unexpected binary version {version!r}")
    destinations = {
        "linux": ("linux-x86_64", "gztar"),
        "darwin": ("macos-arm64", "gztar"),
        "win32": ("windows-x86_64", "zip"),
    }
    platform, archive_format = destinations[sys.platform]
    name = f"unpaxer-v{version}-{platform}"
    destination.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="unpaxer-package-") as temporary:
        bundle = Path(temporary) / name
        bundle.mkdir()
        executable = bundle / binary.name
        shutil.copy2(binary, executable)
        if bridge is not None:
            shutil.copy2(bridge.resolve(), bundle / bridge.name)
        if visual is not None:
            shutil.copytree(visual.resolve(), bundle / "visual", symlinks=True)
        project = Path(__file__).resolve().parents[1]
        for document in ("LICENSE", "NOTICE"):
            shutil.copy2(project / document, bundle / document)
        licenses = bundle / "licenses"
        if bridge is not None:
            go_notices(project, licenses)
        if sys.platform == "win32":
            windows(bundle, licenses)
        else:
            libraries = bundle / "lib"
            libraries.mkdir()
            (macos if sys.platform == "darwin" else linux)(executable, libraries, licenses)
        print(shutil.make_archive(str(destination.resolve() / name), archive_format, temporary, name))


def main():
    parser = argparse.ArgumentParser(description="Package one native UNpaXer binary and its runtime libraries.")
    parser.add_argument("binary", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--bridge", type=Path, help="include the Go recipe wrapper")
    parser.add_argument("--visual", type=Path, help="include the portable visual worker")
    args = parser.parse_args()
    package(args.binary, args.destination, args.bridge, args.visual)


if __name__ == "__main__":
    main()
