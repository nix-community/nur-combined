"""With Secure Boot on, the installed image boots, and files on the ESP add nothing to it.

Anyone with access to the disk can write to the ESP. A boot entry can start the
genuine, signed image and give it another initrd, which nothing verifies.
"""

import os
import subprocess
from pathlib import Path

from vm import VM


def make_secure_vars():
    """Make db.key and db.pem, and vars.fd with Secure Boot on that trusts them."""
    subprocess.run(
        "openssl req -new -x509 -newkey rsa:2048 -nodes -subj /CN=test/ -days 30"
        " -keyout db.key -out db.pem",
        shell=True,
        check=True,
    )
    guid = "a2f3e9c4-5d0b-4e7e-9c55-3f1f0c1d2b6a"
    subprocess.run(
        [
            "virt-fw-vars",
            "--input",
            os.environ["OVMF_VARS"],
            "--output",
            "vars.fd",
            "--secure-boot",
            "--set-pk",
            guid,
            "db.pem",
            "--add-kek",
            guid,
            "db.pem",
            "--add-db",
            guid,
            "db.pem",
        ],
        check=True,
    )
    return "vars.fd"


secure_vars = make_secure_vars()
os.makedirs("esp")
subprocess.run(
    [os.environ["INSTALLER"], os.environ["IMAGE"], "esp", "db.key", "db.pem"],
    check=True,
)
subprocess.run(
    [
        "sbsign",
        "--key",
        "db.key",
        "--cert",
        "db.pem",
        "--output",
        "boot.efi",
        os.environ["SYSTEMD_BOOT"],
    ],
    check=True,
)

# Not in the image, so the signed initrd does not overwrite it. The init script
# loads the loop module.
config = Path("injected/etc/modprobe.d/injected.conf")
config.parent.mkdir(parents=True)
config.write_text("install loop /bin/touch /run/injected\n")
subprocess.run(
    "find . -mindepth 1 | cpio --quiet -o -H newc -R 0:0 > ../injected.cpio",
    shell=True,
    check=True,
    cwd="injected",
)
Path("injected.conf").write_text(
    "title Alpine Recovery\nlinux /EFI/Linux/alpine-recovery.efi\ninitrd /injected.cpio\n"
)
Path("loader.conf").write_text("timeout 0\ndefault injected.conf\n")
Path("injected.cred").write_text("injected")

vm = VM(
    "boot.efi",
    secure_vars=secure_vars,
    esp_files={
        "EFI/Linux/alpine-recovery.efi": "esp/EFI/Linux/alpine-recovery.efi",
        # systemd-stub looks for more files in these two directories.
        "EFI/Linux/alpine-recovery.efi.extra.d/local.cred": "injected.cred",
        "loader/credentials/global.cred": "injected.cred",
        "loader/entries/injected.conf": "injected.conf",
        "loader/loader.conf": "loader.conf",
        "injected.cpio": "injected.cpio",
    },
)
vm.boot()

# Otherwise the rest would prove nothing. Four bytes of attributes come first.
efivars = "/sys/firmware/efi/efivars"
assert vm.run(f"od -An -t u1 {efivars}/SecureBoot-*").split()[4:] == ["1"]
entry = vm.run(f"tail -c +5 {efivars}/LoaderEntrySelected-* | tr -d '\\0'")
assert entry.strip() == "injected.conf", entry

# The kernel accepts its own modules.
vm.run("lsmod | grep -q ^btrfs && lsmod | grep -q ^dm_crypt")

found = [
    path
    for path in [
        "/run/injected",
        "/etc/modprobe.d/injected.conf",
        "/.extra/credentials/local.cred",
        "/.extra/global_credentials/global.cred",
    ]
    if vm.run_status(f"test -e {path}")[0] == 0
]
vm.run("ls -laR /.extra 2>/dev/null || true")
assert not found, f"unsigned files got into the signed image: {found}"
vm.stop()
