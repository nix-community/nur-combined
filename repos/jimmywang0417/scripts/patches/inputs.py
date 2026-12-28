"""Only repository-owned paths and Nix-verified sources enter the repair loop."""

from dataclasses import dataclass
from pathlib import Path
import subprocess
import tarfile

from .syntax import require, one

ROOT = Path(__file__).resolve().parents[2]
TRAY, DSH, CC, IDE = "paseo-tray", "dsh-gtk", "cc-switch", "deveco-studio"
PANEL = "src/components/settings/sections/GeneralSection.tsx"
BACK = "src-tauri/src/"
DEFAULT = "@linuxQuickPanelDefault@"
LOCALES = tuple(f"src/i18n/locales/{lang}.json" for lang in
                ("de", "en", "ja", "ko", "ru", "tr", "zh-TW", "zh"))


@dataclass(frozen=True)
class Rule:
    patch: str
    paths: tuple[str, ...]
    repo: str
    aur: str
    contract: str


RULES = {
    TRAY: Rule("manual-daemon.patch", ("src/config.rs", "src/state.rs"),
               "ArcticLampyrid/paseo-tray", "paseo-tray-git", "explicit daemon lifecycle"),
    DSH: Rule("local-session.patch", ("dsh-gtk.c",), "abcabc0330/dsh-gtk", DSH,
              "loopback token, headless options and indicator fallback"),
    CC: Rule("linux-quick-panel-toggle.patch", (
        BACK+"commands/settings.rs", BACK+"settings.rs", BACK+"tray.rs",
        BACK+"tray_panel.rs", PANEL, *LOCALES, "src/types.ts",
        "tests/components/GeneralSection.trayStyle.test.tsx"),
        "farion1231/cc-switch", CC, "persist the Linux tray switch across UI and backend"),
    IDE: Rule("reuse-tools.patch", ("PKGBUILD",), "alex3236/devecostudio-linux",
              "deveco-studio", "reuse verified command line tools and SDK"),
}


def patch_path(pkg):
    return Path("pkgs", pkg, RULES[pkg].patch)


def run(*cmd, cwd=ROOT, timeout=120, **kwargs):
    return subprocess.check_output(cmd, cwd=cwd, text=True, timeout=timeout, **kwargs)


def nix_build(root, *args, timeout=2400):
    return Path(run("nix", "build", "--no-write-lock-file", "--fallback", "--no-link",
                    "--print-out-paths", "--print-build-logs", *args, cwd=root, timeout=timeout).strip().splitlines()[0])


def read_files(pkg, directory):
    files = {}
    for key in RULES[pkg].paths:
        path = directory / key
        require(path.resolve() == path and path.is_file() and path.stat().st_size < 4_000_000,
                "missing, oversized or linked source: " + key)
        files[key] = path.read_text(encoding="utf-8")
    if pkg == IDE:
        files["PKGBUILD"] = files["PKGBUILD"].replace("7z x -y", "7zz x -y")
    return files


def source(pkg, root):
    if pkg == IDE:
        directory = nix_build(root, "--impure", "--expr", """
            let f = builtins.getFlake (toString ./.);
                p = f.inputs.nixpkgs.legacyPackages.x86_64-linux;
            in p.callPackage ./pkgs/deveco-studio/linux.nix {}""")
    else:
        directory = nix_build(root, ".#" + pkg + ".src")
    if pkg == DSH:
        with tarfile.open(directory, "r:gz") as archive:
            f = one((x for x in archive if Path(x.name).name == "dsh-gtk.c"), "C source")
            require(f.isfile() and f.size < 2_000_000, "invalid C source")
            return {"dsh-gtk.c": archive.extractfile(f).read().decode()}
    return read_files(pkg, directory)
