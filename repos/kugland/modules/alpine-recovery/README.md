# alpine-recovery

Options: `boot.alpineRecovery`

A recovery system for x86_64 hosts that boot with
[lanzaboote](https://github.com/nix-community/lanzaboote) or systemd-boot: Alpine's kernel and
userland in a single UKI on the ESP, listed after the NixOS generations in the boot menu. The
initramfs is the whole system, so it runs from RAM and works when the NixOS disks do not.

Anyone at the keyboard gets a root shell in it, without a password.

## Usage

```nix
{
  imports = [ inputs.kugland.modules.nixos.alpineRecovery ];
  boot.alpineRecovery.enable = true;
}
```

Here `inputs.kugland` is this repository added as a flake input
(`kugland.url = "github:kugland/nur-packages";`). The module builds the image with the host's own
`pkgs`, so it needs no overlay. The first build downloads about 270 MB of the Alpine Extended ISO.

## Where things are

| Path                                      | Contents                                                            |
| ----------------------------------------- | ------------------------------------------------------------------- |
| `modules/alpine-recovery/default.nix`     | `enable`, imports the other files                                   |
| `modules/alpine-recovery/image.nix`       | The image for this host, its boot entry and general settings        |
| `modules/alpine-recovery/contents.nix`    | Extra packages, drivers and firmware, Wi-Fi, microcode              |
| `modules/alpine-recovery/console.nix`     | Keymap, font, consoles and help text                                |
| `modules/alpine-recovery/disks.nix`       | Crypttab and fstab options, warnings about unsupported disks        |
| `modules/alpine-recovery/boot-loader.nix` | Signing, boot loader hooks                                          |
| `pkgs/alpine-recovery/iso.nix`            | Alpine version and ISO address                                      |
| `pkgs/alpine-recovery/apks.nix`           | All packages on the ISO, without most firmware                      |
| `pkgs/alpine-recovery/rootfs.nix`         | Root tree: core packages, kernel modules, firmware                  |
| `pkgs/alpine-recovery/default.nix`        | Arguments of the image, initramfs and UKI                           |
| `pkgs/alpine-recovery/stub.nix`           | systemd-stub, patched to accept only signed contents                |
| `pkgs/alpine-recovery/compose.nix`        | Loads the characters that the keymap's dead keys make               |
| `pkgs/alpine-recovery/disks.nix`          | Generates the crypttab and fstab                                    |
| `pkgs/alpine-recovery/install.nix`        | Copies the image to the ESP, signed if there is a key               |
| `pkgs/alpine-recovery/files/`             | Init, helper commands and shell config of the image                 |
| `pkgs/alpine-recovery/tests/`             | Flake checks, many of them in a QEMU VM                             |
| `dev/`                                    | Flake with the inputs that only the checks need, such as lanzaboote |

## How it works

- **Installation**: with lanzaboote, the module wraps its install hook. With plain systemd-boot, it
  uses `extraInstallCommands`. After the boot loader is installed, the image is written to
  `EFI/Linux/alpine-recovery.efi` on the ESP. This happens at activation because the private key
  must stay out of the Nix store. A failure here only prints a warning during the rebuild.
- **Signing**: `signing.enable` is on with lanzaboote, using its keys, and off otherwise. Hosts with
  plain systemd-boot and their own Secure Boot keys can turn it on and set `signing.keyFile` and
  `signing.certFile`.
- **Only signed contents**: the signature covers the kernel, its parameters, the initramfs and the
  microcode. The original systemd-stub also adds unsigned files from the ESP to the initramfs: an
  `initrd` from a boot entry, credentials and extensions. With them, anyone who can write to the ESP
  could run commands as root in the signed image. `stub.nix` removes that, and the
  `alpine-recovery-unsigned-initrd` check tries it. If a new systemd changes that code, the stub
  does not build until its patch is adapted.
- **Skipping**: `alpine-recovery.stamp`, next to the image, records the image's store path and the
  certificate's hash, or `unsigned`. While it matches and the image is intact, the image is not
  written again.
- **Per-host disks**: the module generates a crypttab and an fstab from the host's own
  configuration, for `nixos-unlock`, `nixos-mount` and `discard-hibernation`. The fstab has the
  filesystems needed for boot, the ESP and XBOOTLDR partitions, `extraMountPoints` (`/home` by
  default) and swap. The plain `.#alpine-recovery` package has neither, so there `nixos-unlock` and
  `nixos-mount` refuse to run.
- **What the image cannot mount**: devices in `/dev/disk/by-id` and `by-path`, LVM, RAID, ZFS,
  tmpfs, bind mounts, swap files, and filesystems without a driver in the image. The rebuild warns,
  with the reason, if that affects `/`, `/nix`, a LUKS volume, or any other disk that should be in
  the tables. For `/`, the warning also says whether mounting by hand works instead. It cannot tell
  if a filesystem given by UUID is on LVM or RAID. LVM volumes can still be activated by hand, with
  `vgchange -ay`. Setting `crypttab` or `fstab` replaces the generated text and turns its warnings
  off.
- **Package source**: Alpine deletes superseded packages from its mirrors but keeps the release
  ISOs, so packages come from the Extended ISO. `apks.nix` is a fixed-output derivation, and the
  system closure keeps its output (about 260 MB, see `keepPackages`), so updating nixpkgs does not
  download them again. Most of the 1.5 GB ISO is firmware, so `apks.nix` downloads only the parts
  with the packages. The mirror must support range requests.

## Commands in the image

| Command                        | Purpose                                                 |
| ------------------------------ | ------------------------------------------------------- |
| `nixos-unlock`                 | Unlock the host's LUKS volumes                          |
| `nixos-mount [DIR]`            | Mount NixOS from disks that are unlocked                |
| `nixos-chroot [DIR]`           | Enter a NixOS system that is already mounted            |
| `discard-hibernation [DEVICE]` | Drop a hibernated session from the swap                 |
| `net-up`                       | Get an address by DHCP on the wired interfaces          |
| `wifi-up [SSID]`               | Connect to a Wi-Fi network                              |
| `gparted-up`                   | Download GParted and X into RAM and run GParted         |
| `gpm-up`                       | Download gpm into RAM, to copy and paste with the mouse |

`DIR` defaults to `/mnt`. To enter the host's NixOS, run `nixos-unlock`, `nixos-mount` and
`nixos-chroot` in that order. Each does only its own step. `nixos-unlock` and `nixos-mount` exit
with 1 if a volume stays locked or a filesystem is not mounted.

If NixOS is hibernated, run `discard-hibernation` before mounting its disks read-write: resuming the
old session afterwards can corrupt them.

`wifi-up` lists the networks, asks for the password, and gets an address like `net-up`. It supports
WPA2, WPA3, open and hidden networks, but not WPA Enterprise or WEP. The password stays in RAM.

`gparted-up` downloads its packages from Alpine's mirror each time the image is booted, because
GParted and X would add about 90 MB to it, and they are not on the ISO. That is a download of about
120 MB, and takes about 350 MB of RAM. The keyboard layout in X is the host's
`services.xserver.xkb`, including `extraLayouts`. If the host does not set a layout there, it
follows `keymap`, through systemd's `kbd-model-map`. For a keymap that is not listed there, or that
is a file, X uses the `us` layout and the command warns. Set `xkb.layout` to choose one.

`gpm-up` also downloads its package each time the image is booted. Until it runs, the mouse does
nothing on the console.

## Wi-Fi

`wifi.enable` adds `wifi-up`, `wpa_supplicant` and the drivers for common cards, about 9 MB. It is on
by default if the host uses `wpa_supplicant` or `iwd`, also through NetworkManager, and always in the
plain `.#alpine-recovery` package. A host with NetworkManager but no Wi-Fi card can turn it off. Most
cards also need firmware, which would be far too large for all of them, so each host names the files
for its own card in `extraFirmware`. For example:

```nix
# Intel AX210
boot.alpineRecovery.extraFirmware = [ "iwlwifi-ty-a0-gf-a0*" ];
# MediaTek MT7922
boot.alpineRecovery.extraFirmware = [ "mediatek/WIFI_*MT7922*" ];
```

To find the names, boot the image without them and run `wifi-up`: it shows what the kernel said about
missing firmware. They must fit Alpine's kernel, which can want other versions than the one in NixOS,
so a pattern without the version is safer. Try `wifi-up` once on each host before relying on it: the
checks use simulated cards, which need no firmware.

## Options for a host

All are in `boot.alpineRecovery`. Their descriptions are in the module.

| Purpose              | Options                                                                     |
| -------------------- | --------------------------------------------------------------------------- |
| Contents             | `extraPackages`, `extraKernelModules`, `extraFirmware`, `extraInitCommands` |
| Wi-Fi                | `wifi.enable`                                                               |
| Microcode            | `microcode.intel`, `microcode.amd` (follow `hardware.cpu`)                  |
| Console              | `keymap`, `font` (follow `console`), `xkb.*`, `consoles`, `helpText`        |
| Disks                | `crypttab`, `fstab`, `extraMountPoints`                                     |
| Boot menu and system | `title`, `sortKey`, `kernelParams`, `hostName`, `mirror`                    |
| Build and signing    | `package`, `image` (read-only), `keepPackages`, `signing.*`                 |

AMD graphics use the UEFI framebuffer, because `amdgpu` does not start without its firmware. For
native resolution, add `amdgpu` to `extraKernelModules` and the files for the card to
`extraFirmware`. Alpine's `linux-firmware-*` packages do not work in `extraPackages`.

## Changing every image

- **Add an Alpine package** that is on the Extended ISO: add it to `corePackages` in `rootfs.nix`.
  No hash changes.
- **Add a driver**: add the module to `modules` in `rootfs.nix`; its dependencies follow
  automatically. Only listed modules exist in the image. Add it to `files/modules-load` too if it
  has to be loaded at boot instead of on demand. A filesystem also goes in `fsTypes` in
  `pkgs/alpine-recovery/disks.nix`.
- **Add a helper command**: put the script in `files/`, install it in the `initrd` derivation in
  `default.nix`, and describe it in the help text in `files/help`. Hosts that set `helpText` do not
  get the new text, unless they add to the default.

The `alpine-recovery-image` check fails if the default image exceeds 150 MB. The size of a host's
own image is not limited.

## Testing

The VM checks need KVM.

```bash
# Every check. Other packages in this flake are unfree.
NIXPKGS_ALLOW_UNFREE=1 nix flake check --impure -L

# A single check; the names are in pkgs/alpine-recovery/tests/
nix build --no-link -L .#checks.x86_64-linux.alpine-recovery-boot

# The generic image, without any host's settings, to try by hand in a VM
nix build .#alpine-recovery
```

The checks have no internet access, so they only cover how `gparted-up` fails, and run `gpm-up` with
nixpkgs' gpm. Try the rest by hand in a VM with a display.

`ci.nix` skips the image, so CI does not build it or push it to the binary cache.

The checks build most variants of the image with `compressionLevel = 1`, which is much faster. The
`boot` check uses the level of the installed image.

## Updating Alpine

1. In `pkgs/alpine-recovery/iso.nix`, change `version` and `branch`.
2. Change the version in the `alpine-recovery-image` check in
   `pkgs/alpine-recovery/tests/default.nix`.
3. The hash in `apks.nix` only changes with the ISO. Set `outputHash` there to an empty string,
   build `.#alpine-recovery.apks`, and copy in the hash it reports. This downloads about 270 MB.
   The hash published next to the ISO cannot be used, since the ISO is not downloaded whole.
4. Run every check, as shown above, and try `gparted-up` and `gpm-up` by hand.

## Removing it from a host

Disabling `boot.alpineRecovery.enable` leaves `alpine-recovery.efi` and `alpine-recovery.stamp` in
`/boot/EFI/Linux`. Delete them by hand.

## Revoking old images

An image that was signed once stays valid for Secure Boot, even if it is deleted or replaced: anyone
who can write to the ESP can put a copy back. Images built before `stub.nix` was added accept
unsigned files, so hosts that installed one signed should revoke it. Either add the hash of each such
image to the firmware's `dbx`, or replace the `db` key, sign everything again and remove the old
certificate from the firmware.
