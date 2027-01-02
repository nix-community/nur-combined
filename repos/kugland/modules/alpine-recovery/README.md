# alpine-recovery

Options: `boot.alpineRecovery`

Keeps a recovery system on the ESP of x86_64 hosts that boot with
[lanzaboote](https://github.com/nix-community/lanzaboote) or systemd-boot. It
is Alpine Linux in a single file, listed after the NixOS generations in the
boot menu. It runs from RAM, so it works when the NixOS disks do not. Anyone
at the keyboard gets a root shell in it, without a password. If the TPM
unlocks the disks without a PIN, that can be enough to decrypt them.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.alpineRecovery ];
  boot.alpineRecovery.enable = true;
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`). The first build downloads
Alpine's Extended ISO, about 1.5 GB.

## Options

| Option               | Default                          | Description                                                        |
| -------------------- | -------------------------------- | ------------------------------------------------------------------ |
| `enable`             | `false`                          | Install the image.                                                 |
| `package`            | `alpine-recovery` from here      | The image to customize.                                            |
| `image`              | read-only                        | The image for this host, before it is signed.                      |
| `extraPackages`      | `[ ]`                            | More Alpine packages, from the Extended ISO.                       |
| `extraKernelModules` | `[ ]`                            | More modules from Alpine's kernel.                                 |
| `extraFirmware`      | `[ ]`                            | Firmware files, see [Wi-Fi firmware](#wi-fi-firmware).             |
| `extraMountPoints`   | `[ "/home" ]` if the host has it | What `nixos-mount` mounts besides the filesystems needed for boot. |
| `keymap`             | `"us"`                           | Alpine's keymap for the consoles.                                  |
| `xkbLayout`          | `"us"`                           | Keyboard layout in `gparted-up`.                                   |
| `font`               | `config.console.font`            | Font of the consoles.                                              |

`package.override` sets the rest, such as `kernelParams`, `hostName` and
`mirror`. To start from the default package, use
`options.boot.alpineRecovery.package.default.override { … }`.

## How it works

The image is installed right after the boot loader. If that fails, the rebuild
prints a warning and NixOS is installed normally. With lanzaboote, the image
is signed with lanzaboote's keys, and ignores unsigned files on the ESP. With
plain systemd-boot, it is not signed.

The image knows the host's LUKS volumes, filesystems and swap from its NixOS
configuration. It cannot use LVM, RAID (except btrfs's own), ZFS, tmpfs, bind
mounts, swap files, disks given by `/dev/disk/by-id` or `by-path`, or
filesystems that it has no driver for. The rebuild warns about these, but can
miss RAID and LVM.

## Commands in the image

| Command                        | Purpose                                                 |
| ------------------------------ | ------------------------------------------------------- |
| `nixos-unlock [NAME]`          | Unlock the host's LUKS volumes, or one of them          |
| `nixos-mount [DIR]`            | Mount NixOS at `DIR`, or at `/mnt`                      |
| `nixos-chroot [DIR]`           | Enter the NixOS mounted there                           |
| `discard-hibernation [DEVICE]` | Discard a hibernated session from the swap              |
| `net-up [INTERFACE...]`        | Get an address by DHCP on the wired interfaces          |
| `wifi-up`                      | Connect to a Wi-Fi network                              |
| `gparted-up`                   | Download GParted and X into RAM, and run GParted        |
| `gpm-up`                       | Download gpm into RAM, to copy and paste with the mouse |

To enter NixOS, run `nixos-unlock`, `nixos-mount` and `nixos-chroot`, in that
order. If NixOS is hibernated, run `discard-hibernation` before `nixos-mount`,
which mounts the disks read-write: resuming the old session afterwards can
corrupt them.

`wifi-up` cannot join OWE, WPA Enterprise or WEP networks. `gparted-up`
downloads about 120 MB, again after each boot.

## Wi-Fi firmware

The image has drivers for common cards, but most cards also need firmware.
Name the files for the host's card in `extraFirmware`:

```nix
# Intel AX210
boot.alpineRecovery.extraFirmware = [ "iwlwifi-ty-a0-gf-a0*" ];
```

To find the names, boot the image and run `wifi-up`. If no card works, it
shows what the kernel said about missing firmware. Leave the version out of
the pattern, because Alpine's kernel can want another one than NixOS does. Try
`wifi-up` once on each host before relying on it.

## Changing the image

In `pkgs/alpine-recovery/`, add packages and drivers for every image to
`contents.nix`. A new command is an executable file in `root/usr/bin/`, and
needs a line in the help text, `root/etc/recovery-help`.

## Testing

The checks need KVM. In Bash or Zsh:

```bash
nix build --no-link -L .#checks.x86_64-linux.alpine-recovery-{apk,boot,chroot,contents,disks,install,module,mount,network,secureboot,systemd-boot,unknown-names,wifi}
```

They have no internet access and only simulated Wi-Fi cards. Try `gparted-up`,
`gpm-up` and a real Wi-Fi card by hand.

## Updating Alpine

1. In `pkgs/alpine-recovery/apks.nix`, change `version` and `branch`, and set
   `hash` to `""`.
2. Build `.#alpine-recovery.apks`, and copy the hash that it reports.
3. Run the checks, and try by hand what they do not cover.

## Removing it from a host

After disabling the module, delete `alpine-recovery.efi` and
`alpine-recovery.stamp` from `EFI/Linux` on the ESP.
