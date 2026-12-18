# Souheab's NUR packages

My personal package repository for the [Nix User Repository (NUR)](https://github.com/nix-community/NUR).

## Packages

| Attribute | Description |
| --- | --- |
| `anything-llm` | [AnythingLLM](https://github.com/Mintplex-Labs/anything-llm), an all-in-one AI application for documents and agents |
| `claude-desktop` | [Claude Desktop](https://support.claude.com/en/articles/10065433-install-claude-desktop), Anthropic's official Linux beta for x86_64 and ARM64 |
| `garlic-transfer` | [GarlicTransfer](https://github.com/earthonion/GarlicTransfer), a PS5 save download and upload tool |
| `koharu` | [Koharu](https://github.com/koharu-rs/koharu), an AI-powered manga translator for Linux x86_64 and ARM64 |
| `open-pencil` | [OpenPencil](https://github.com/open-pencil/open-pencil), an open-source design editor |
| `pdfcraft` | [PdfCraft](https://github.com/storytold/pdfcraft), an open-source PDF reader and editor written in Rust |

## Claude Desktop

Claude Desktop is proprietary and requires allowing unfree packages. To run it
from this checkout:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix run .#claude-desktop --impure
```

With NUR configured, add `nur.repos.souheab.claude-desktop` to your packages and
enable `nixpkgs.config.allowUnfree = true;` (or an appropriate allowlist).

The package uses the official Debian release inside a Nix FHS environment and
includes desktop entries, icons, QEMU, and UEFI firmware. Cowork additionally
requires hardware virtualization and access to `/dev/kvm`; on NixOS, add your
user to `users.users.<name>.extraGroups = [ "kvm" ];`, then log out and back in.
A desktop portal and a Secret Service provider such as GNOME Keyring should be
configured through your desktop environment. Updates are managed by Nix.

## Koharu

Run `nix run .#koharu` from this checkout, or add `nur.repos.souheab.koharu`
to your packages with NUR configured.

The package wraps the official Debian release in a Nix FHS environment and
includes the desktop launcher and icons. Koharu downloads models and ML
runtimes on demand, so their first use requires network access and additional
disk space. Install application updates through Nix.

The editor requires Vulkan-capable graphics drivers and uses X11 (XWayland
on Wayland desktops). On NixOS, enable `hardware.graphics.enable = true;`
and configure the appropriate driver for your GPU. GPU inference support
depends on the hardware and upstream runtime requirements.

## GarlicTransfer

Run `nix run .#garlic-transfer` from this checkout, or add
`nur.repos.souheab.garlic-transfer` to your packages with NUR configured.

The package runs the upstream application on nixpkgs' Electron with a Python
environment that provides `cryptography` and `psutil`. Settings, pairing data
and external skins are stored in `~/.config/garlic-transfer`. Install
application updates through Nix.

Pairing and PC-to-PS5 uploads bind privileged ports through `pkexec`, and the
PS5 connects back to the PC on TCP ports 1004–1005 and UDP port 1006. On
NixOS, the `garlic-transfer` module installs the package, enables polkit and
the setuid `pkexec` wrapper, registers upstream's polkit action, and can open
those ports:

```nix
{
  imports = [ (import /path/to/this/repo/nixos-modules).garlic-transfer ];

  programs.garlic-transfer = {
    enable = true;
    openFirewall = true;
  };
}
```

With flakes, import `inputs.<this-repo>.nixosModules.garlic-transfer` instead.
A polkit authentication agent must be running in your desktop session; GNOME
and Plasma provide one.
