# Miodroid

Miodroid packages Waydroid with separate executable, service, D-Bus, Polkit,
nftables, desktop, and state names so it can be installed alongside upstream
Waydroid. The runtime is based on Waydroid 1.6.3, with the community
multi-instance and Android 13–16 vendor-detection patches attributed in
`package.nix`, Valve Lepton-style rootless container support, and optional
NVIDIA GPU acceleration from
[Shiro836/waydroid-nvidia](https://github.com/Shiro836/waydroid-nvidia) (`v0.4.0`).

## Rootful

Enable `virtualisation.miodroid.enable` in NixOS. The system container manager
uses the system bus (`id.miodro.Container`); start the desktop session as your
normal desktop user with `miodroid session start`. On `x86_64-linux`, the
default image bundle is built with Robotnix from pinned LineageOS 20 / Waydroid
sources. `imagePackage = null` selects OTA images (default on non-`x86_64`
platforms), and `pkgs.miodroid-images.a16` selects Android 16.

Rootful Binder device names and mounts are Miodroid-specific. Named bridges use
short hashed names (`miodro-<hash>`), container MAC addresses derive from the
work directory, rootful subnets use `172.29.x.0/24` with the gateway outside the
DHCP pool, and `miodroid-net.sh` isolates its nftables rules in per-bridge
tables (`miodroid_miodroid0`, `miodroid_miodro_<hash>`) while matching
`config.networking.nftables.enable` so it never collides with upstream Waydroid
or `lxc-net`. A conflicting selected subnet fails explicitly instead of sharing
another instance's network. Desktop entries preserve each instance's environment
and use separate filenames.

## Rootless

Enable `virtualisation.miodroid-rootless.enable` on the host and
`programs.miodroid-rootless.enable` in Home Manager. Either set
`virtualisation.miodroid-rootless.enableForAllNormalUsers = true` (or
`virtualisation.miodroid-rootless.users = [ "alice" "bob" ]`) so the NixOS
module adds each account to the configured Miodroid group and `lxc-user` and
allocates deterministic, non-overlapping subordinate UID/GID ranges (2097152
IDs per user derived from `uid`), or configure group membership and
`subUidRanges`/`subGidRanges` (at least 131072 IDs each) manually. The usual
automatic 65536-ID allocation is too small. The kernel
needs Binderfs, user namespaces, and FUSE. NixOS prepares the LXC network bridge
and the normal LXC/FUSE mapping helpers; the container manager itself runs as
the desktop user, with cgroup delegation. The Home Manager package supplies a
`miodroid` CLI that selects rootless mode for shell commands and desktop
entries. Its user services use the same mode, image strategy, work directory,
and optional instance name, and initialize directly against a declarative
`imagePackage` store bundle without duplicating multi-GiB images into
`$workDirectory/images`.

A small static bootstrap mounts Binderfs inside LXC's own user/mount namespace
(`MS_NOSUID | MS_NOEXEC`) and explicitly allocates missing Binder devices before
executing Android init. The manager and desktop services access those same
devices through the running container's process root. No host device nodes or
sibling mount namespaces are needed, and stopping LXC releases the mount.
`hostBinderfs` is retained only for external tools requiring legacy host nodes.
Restart and guest-initiated reboots refresh all desktop Binder services against
the new container's devices.

Desktop and GPU sockets (Wayland, PulseAudio, and rootless Venus) are forwarded
through private per-session proxies. The proxies preserve `SCM_RIGHTS` file
descriptors needed for Wayland buffers, PulseAudio shared memory, and Venus
`dmabuf`/`sync_file` handles, as well as half-close stream replies. Original
socket and runtime-directory permissions are unchanged. Android kernel logging
uses `/dev/null`, not a writable host `/dev/kmsg`.

Read-only images with writable FUSE overlays are the default (`overlay`). The
`grow` strategy remains available for compatibility; it checks and enlarges
private image copies. Both host and Home Manager image strategies must match.
Converted image cache keys in `$MIODROID_WORK/raw-images` include resolved
source path, size, modification time, and growth mode so Nix store symlink
updates and OTA replacements invalidate cleanly.

Container root maps to the desktop UID/GID, other IDs use the account's actual
subordinate ranges, and the last subordinate ID is reserved for Android's
`INT_MAX` UID/GID. Missing or undersized ranges fail instead of silently using
another account's IDs. Larger ranges are needed for additional Android users:
Android user N uses app IDs starting at `N * 100000`. Allocate nonoverlapping
ranges large enough for the users you intend to run. For example, with an
otherwise unused range:

```nix
users.users.alice = {
  extraGroups = [ "miodroid" "lxc-user" ];
  subUidRanges = [{ startUid = 100000; count = 2097152; }];
  subGidRanges = [{ startGid = 100000; count = 2097152; }];
};
```

Named instances use `miodroid -I NAME`; names contain 1–48 letters, digits, and
underscores. Rootless default state is `$XDG_DATA_HOME/miodroid.NAME` (or
`~/.local/share/miodroid.NAME`). `MIODROID_WORK` overrides the whole instance
state directory. Every instance must have its own directory. Host rootful and
rootless NixOS modes are mutually exclusive; upstream Waydroid remains separately
named.

## NVIDIA GPU Acceleration (`Shiro836/waydroid-nvidia` `v0.4.0`)

NVIDIA acceleration supports **LineageOS 20 (Android 13, `x86_64-linux`)** in
**both rootful and rootless modes** across all three upstream driver modes
(`nvidia-prolapse`, `glibc-shim`, and `venus`).

### Prerequisites
- NVIDIA kernel module loaded with `nvidia-drm.modeset=1` (`hardware.nvidia.modesetting.enable = true;`).
- Wayland compositor running on the NVIDIA GPU.
- `glibc-shim`: NVIDIA driver `>= 550` and `hardware.graphics.enable32Bit = true;` (uses NixOS `/run/opengl-driver{,-32}/lib`).
- `venus`: open NVIDIA kernel module (`hardware.nvidia.open = true;`, Turing+) and `udmabuf` (loaded automatically by the NixOS module).
- Rootless `nvidia-prolapse` / `glibc-shim`: `/dev/nvidia*` and `/dev/dri/renderD*` must remain world-accessible (`0666`, NVIDIA's default `NVreg_DeviceFileMode`).

### Rootful NVIDIA Setup
```nix
virtualisation.miodroid = {
  enable = true;
  nvidia = {
    enable = true; # selects pkgs.miodroid-nvidia and pkgs.miodroid-images.a13 automatically
    # mode = "nvidia-prolapse"; # or "glibc-shim" or "venus"
    # nativeGl = "off";         # or "on" (for nvidia-prolapse / glibc-shim)
    # refreshRate = 144;        # optional Hz override
  };
};
```
After `nixos-rebuild switch` (and after every NVIDIA driver update), run:
```bash
sudo miodroid-nvidia-setup
miodroid session start
```

### Rootless NVIDIA Setup
```nix
# NixOS host configuration:
virtualisation.miodroid-rootless = {
  enable = true;
  nvidia.enable = true;
};

# Home Manager configuration:
programs.miodroid-rootless = {
  enable = true;
  nvidia.enable = true;
};
```
Then as your normal desktop user (no `sudo`):
```bash
miodroid-nvidia-setup
systemctl --user restart miodroid-container miodroid-session
```
Enabling `nvidia.enable = true` defaults `imagePackage` to `pkgs.miodroid-images.a13`
(official LineageOS 20 `system.img` + `vendor.img`), which allows switching freely
between `nvidia-prolapse`, `glibc-shim`, `venus`, and `--restore-official-vendor`.
(`pkgs.miodroid-images.l20-nvidia` is also provided as a standalone bundle with
the `nvidia-prolapse` `vendor.img` pre-packed.) When `images_path` points to a
read-only `/nix/store` bundle, `miodroid-nvidia-setup` automatically creates a
writable `$MIODROID_WORK/images` directory symlinking `system.img` to the store
and installing the gated `nvidia-prolapse` `vendor.img` alongside it.

## Automated checks

```bash
nix build .#miodroid .#miodroid-nftables .#miodroid-iptables .#miodroid-nvidia
nix build .#checks.x86_64-linux.miodroid-desktop-sockets
nix build .#checks.x86_64-linux.miodroid-nvidia-checks
nix build .#checks.x86_64-linux.miodroid-nixos
nix build .#checks.x86_64-linux.miodroid-nixos-rootless
nix build .#checks.x86_64-linux.miodroid-nixos-rootless-grow
```

The VM checks use the pinned image bundle, a real headless Weston compositor,
and a real PulseAudio server. They require KVM. Both modes assert Android boot,
Binder-backed app listing, launch, APK installation and removal, graphics/audio
services, desktop notification delivery, unchanged socket permissions, Android
networking, persistent state, restart, and stop. The APK check uses a generated,
signed test package and verifies Android's package list after each operation.
The rootful check also covers freeze/unfreeze; unprivileged LXC cannot write
`cgroup.freeze` in the delegated user cgroup. The socket check independently
exercises bidirectional data, multi-FD descriptor passing, half-close replies,
transient error recovery, Venus socket proxying, and permission preservation.

Headless software rendering does not validate physical GPU/camera hardware,
live NVIDIA kernel execution, ARM translation, GApps, or every community Android
image.
