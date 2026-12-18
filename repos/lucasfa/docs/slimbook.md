# Slimbook packaging notes

State as of 2026-12-18. Laptop: **Slimbook Hero** (`HERO-RPL-RTX` in
libslimbook: qc71 platform, Intel Raptor Lake + RTX). The Hero-S is a
different, Clevo-based machine (`HERO-S-TGL-RTX`, uses `clevo_platform`).

Upstream organization: <https://github.com/Slimbook-Team>. Local checkouts
in `~/dev/03_slimbookstuff` are stale: `slimbook_service` there is a Dec
2024 snapshot without `.git`, and `qc71_laptop` and
`qc71_laptop_slimbook_fork` are the same fork at the same commit, without
the `led_keyboard.c` the Hero's RGB keyboard needs.

## What is packaged

| Package | Version | Notes |
|---|---|---|
| `libslimbook` | 1.29.0 | `slimbookctl`, udev rule, settings unit, sleep hook |
| `python-slimbook` | 1.27.0 | ctypes bindings, loads libslimbook by store path |
| `linuxPackages_*.qc71_slimbook_laptop` | 1.3.3 | tag on the `generic_slimbook` branch; built against kernels 6.12, 6.17, 6.18 and 7.3.9. Ships a `.ko.cer` (nixpkgs' per-module signing; expected) |
| `slimbook-controlpanel` | 0-unstable-2026-12-18 | Qt6 GUI plus a root D-Bus server; no upstream tags yet |
| `slimbook-service` | 1.0.16-unstable-2026-12-10 | root daemon (`slimbook-service`) plus tray (`slimbookindicator`); 7 commits past 1.0.16, including the power-profiles-daemon/EC sync |

NixOS module `modules/slimbook.nix`:

```nix
imports = [ inputs.nur-lucasfa.nixosModules.slimbook ];  # flake input; or nur.repos.<you>.modules.slimbook
hardware.slimbook.enable = true;         # libslimbook udev rule, settings unit, sleep hook
hardware.slimbook.qc71.enable = true;    # kernel module, loaded at boot
# hardware.slimbook.service.enable      defaults to true
# hardware.slimbook.controlpanel.enable defaults to true
services.power-profiles-daemon.enable = true;  # used by slimbook-service and the control panel
```

How Slimbook OS sets up a Hero (`slimbook-meta-hero`), for comparison:
it installs libslimbook, python-slimbook, slimbook-service,
slimbook-controlpanel and qc71, and recommends `hid-ite8291r3-dkms` and
`slimbook-rgb-keyboard`. It installs **no** quirks and **no** kernel
command-line fixes for the Hero. The ite8291r3 recommendation is shared
with the Titan in the same meta-package; on the Hero, libslimbook drives
the keyboard through qc71's `rgb:kbd_backlight` LED, not ite8291r3.

## Not tested on hardware yet

Everything builds, and the module evaluates into a complete NixOS
system. None of it has run on the laptop:

- `sudo slimbookctl report` (needs root for `dmidecode` and the full journal)
- keyboard colour and brightness surviving reboot and suspend (`slimbook-settings.service` plus `/etc/systemd/system-sleep/slimbook-sleep`)
- `slimbookindicator`: tray icon, notifications on Fn keys, and power profile sync on AC plug/unplug
- the control panel: sensors, TDP and profile switching through its root D-Bus server
- whether `/sys/class/leds/rgb:kbd_backlight` appears with qc71 1.3.3 (it should, if the driver detects `SUPPORT_2_SINGLE_ZONE_KBD`)

## Pending decisions

1. **slimbookrgbkeyboard.** I first said to skip it because I assumed you
   had an Evo, and the app has no Evo case. **On a Hero it is useful**: it
   uses its libslimbook backend, which runs `slimbookctl set-kbd-backlight`.
   That writes `/sys/class/leds/rgb:kbd_backlight/multi_intensity`, which
   is root-only (mode 0644). That code path never calls pkexec. Options:
   - Package it **without** its polkit policies, its pkexec helper and its
     post-suspend script; see the security section for why. Then add a
     module option with a udev rule that makes only that LED's
     `multi_intensity` and `brightness` writable by a group (for example
     `RUN+="chgrp slimbook ..."` and `chmod g+w`). That lets a
     non-setuid `slimbookctl` change the colour.
   - Or skip it. Brightness already works without it: the LED is a
     standard `kbd_backlight`, which UPower, GNOME and KDE control
     directly. The control panel may also cover the colour.
2. **The udev rule above**, whether or not the app gets packaged. It's
   the narrow alternative to a setuid `slimbookctl`.
3. **`pkgs/python-slimbook/license.patch`**: nothing applies it. Wire it
   into `patches` or delete it.

## Left to package

In rough priority order for a Hero:

| Repo | What it is | Status, and relevance to a Hero |
|---|---|---|
| `slimbookrgbkeyboard` | GTK3 keyboard colour app | Hero is supported; see pending decision 1 |
| `slimbook-hardware-quirks` | udev, sleep and audio quirks | **none apply to a Hero** (see below); fits best as module options |
| `slimbook-grub-settings` | kernel command-line fixes | none recommended for a Hero; easy as `boot.kernelParams` options |
| `slbfup` | BIOS/firmware updater (C++ plus a gnu-efi helper) | applies, but it's a risky tool; Makefiles hardcode `/usr/include/efi`, `g++`, `/usr/sbin`; no tags |
| `slimbook-keyboard-dkms` | `clevo_platform` kernel module | Clevo models only (Essential, Elemental, Hero-S); not the Hero |
| `slimbookamdcontroller`, `slimbookintelcontroller` | Python TDP tools | probably superseded by the control panel |
| `slimbookface` | GUI for howdy | needs Slimbook's patched howdy; nixpkgs has stock howdy 3.0.0 |
| `cooltop` | USB temperature display for a CPU cooler | only if you own one |
| `python3-ite8291r3-ctl` | ite8291r3 userspace tool, unmaintained since 2022 | Titan and Creative AI9; libslimbook now does this itself |

Already in nixpkgs: ryzenadj, intel-undervolt, howdy, mission-center,
firestarter, memtest_vulkan, `linuxPackages.{ryzen-smu,yt6801,hid-ite8291r3,qc71_laptop}`.
nixpkgs' `qc71_laptop` is the original pobrn driver from January 2025,
without Slimbook's patches.

Not worth packaging: Ubuntu and Slimbook OS integration (calamares-*,
casper, grub/plymouth/artwork themes, meta packages, base-files,
os-tools), abandoned repos (slimbookbattery, slimbook-touchpad,
slimbooksensortouchpad, keyboard, fwupd, linux-firmware, iwlwifi,
intel-graphics), and non-software (slimbox, samsung).

## Hardware quirks

`slimbook-hardware-quirks` has three quirks, shipped as three Debian
packages. The repo doesn't choose models itself: the per-model
meta-packages in `slimbook-meta` "Recommend" them.

| Debian package | Files | What it does | Models (from slimbook-meta) |
|---|---|---|---|
| `slimbook-quirk-elemental-audio` | `/etc/modprobe.d/` option plus `/usr/lib/firmware/slimbook-quirk-hda-combo.fw` | HDA pin retask (`snd-hda-intel patch=`) so headsets with a mic work in the combo jack. The `.fw` only matches a Realtek ALC255 codec with subsystem `0x1558515a` (Clevo) | Elemental 15. Not in any meta-package; installed by hand |
| `slimbook-quirk-i8042-wakeup` | udev rule | sets `power/wakeup=disabled` on the built-in keyboard (atkbd on serio), to stop spurious wake-ups from suspend | Evo, Creative |
| `slimbook-quirk-i8042-reset` | systemd sleep hook | after resume, unbinds `serio0` from atkbd so the keyboard re-attaches; fixes a keyboard stuck after s2idle | Evo, Creative |

The kernel command-line fixes in `slimbook-grub-settings` are a sister
set (each is a one-line `/etc/default/grub.d/*.cfg`):

| Debian package | Parameter | Purpose, and the models that get it |
|---|---|---|
| `slimbook-grub-ecwake-fix` | `acpi.ec_no_wakeup=1` | spurious EC wake-ups. Evo |
| `slimbook-grub-memsleep-fix` | `acpi.ec_no_wakeup=1` | "provisional workaround for Evo", the same parameter as ecwake. Not in any meta-package any more (the Evo now gets ecwake) |
| `slimbook-grub-gpiowake-fix` | `gpiolib_acpi.ignore_wake=AMDI0030:00@6` | spurious GPIO pin 6 wake-ups on some AMD qc71 systems. Creative |
| `slimbook-grub-psr-fix` | `amdgpu.dcdebugmask=0x610` | disables amdgpu PSR and panel replay (freezes on 6.14+). Excalibur, Evo |
| `slimbook-grub-fbcon-nodefer-fix` | `fbcon=nodefer` | devices refusing to shut down. Evo |
| `slimbook-grub-deepsleep-fix` | `mem_sleep_default=deep` | S3 instead of s2idle. Not in any meta-package |
| `slimbook-grub-amdiommu-fix` | `amd_iommu=off` | "dummy package now". Not in any meta-package |
| `slimbook-grub-plymouth-fix` | `plymouth.use-simpledrm` | Plymouth fighting SDDM. All Slimbook OS 26 installs |

**For the Hero: none of these.** It's Intel, so none of the
AMD-specific ones apply either. If you see spurious wake-ups or a dead
keyboard after resume, the two i8042 quirks are what Slimbook uses on
the Evo and Creative, which are also qc71 machines. On NixOS each is a
couple of lines:

```nix
services.udev.extraRules = ''
  ACTION=="add", SUBSYSTEM=="serio", DRIVERS=="atkbd", ATTR{power/wakeup}="disabled"
'';
environment.etc."systemd/system-sleep/slimbook-i8042-reset".source =
  pkgs.writeShellScript "slimbook-i8042-reset" ''
    [ "$1" = post ] && echo serio0 > /sys/bus/serio/drivers/atkbd/unbind
    exit 0
  '';
boot.kernelParams = [ "acpi.ec_no_wakeup=1" ];  # for example
```

Possible module shape: `hardware.slimbook.quirks.{i8042-wakeup,i8042-reset,elemental-audio}`
and `hardware.slimbook.kernelFixes.{ecwake,gpiowake,psr,fbcon-nodefer,deepsleep}`,
all off by default, perhaps with presets per model.

## Security observations

1. **Setuid `slimbookctl` (upstream design; not done here).** Upstream's
   meson file installs it `rwsr-xr-x` root. The Nix store strips that
   bit, and the module adds no setuid wrapper. For each report script,
   `slimbookctl` calls `setuid(0)` and then `execvp`, passing the caller's
   whole environment. glibc removes `LD_PRELOAD` and similar variables
   for setuid programs, but not `PATH` or other shell variables. `report`
   also writes to `/tmp/slimbook-report-<id>/` as root. Keep it
   non-setuid.
   - What still works without setuid: everything run by root (the settings
     unit, the sleep hook, slimbook-service, the control panel's server),
     and most reads.
   - What needs `sudo`: every `slimbookctl set-*`, `serial` and `report`.
     From the tray indicator, `slimbookctl info` comes out without the
     serial and some SMBIOS fields, and a report is incomplete.
   - The narrow alternative is a udev rule for the exact sysfs files you
     want writable (pending decision 2).
2. **Report scripts' PATH (fixed, commit `6f4ebe6`).** My first version
   ended the scripts' `PATH` with the caller's `$PATH`. With a setuid
   `slimbookctl`, a planted `journalctl` would have run as root. Now:
   store `PATH`, then `/run/current-system/sw/bin:/usr/bin:/usr/sbin:/bin`.
   Tested: a planted `journalctl` is ignored.
3. **slimbookrgbkeyboard's polkit policy: passwordless root.** The policy
   `com.ubuntu.pkexec.slimbook.slimbookrgbkeyboard-restartkb` lets any
   active session run `/usr/bin/slimbookrgbkeyboard-applyconfig-pkexec`
   with no password (`allow_active=yes`). That helper's `cmd` mode runs
   `subprocess.Popen(' '.join(args), shell=True)`, so any process in your
   session can run any command as root. Its other modes call
   `sudo ite8291r3-ctl` and `sudo su -c 'echo ... > /sys/...'`. Don't
   install the policies, the pkexec helper or the post-suspend script; the
   Hero doesn't use them.
4. **slimbook-service** listens on `/var/run/slimbook-service{,-ctl}.socket`
   (zmq), which the root daemon makes mode 0777. Any local user can
   subscribe to events and send control requests. I haven't audited the
   control commands it accepts; worth reading `event-notify.py`'s REP
   handler before relying on it on a multi-user machine.
5. **slimbook-controlpanel**'s D-Bus policy lets anyone (`context="default"`)
   call `com.slimbook.controlpanel`, which runs as root and can set TDP
   and profiles. The same applies on Slimbook OS. Fine on a single-user
   laptop; I haven't audited the server's method arguments.
6. **slimbook-service fetches a news feed** from
   `github.com/Slimbook-Team/slimbook-notifications-feed` and shows its
   entries, links included. Expected behaviour, but it is a network
   request the tray makes on its own.

## Packaging gotchas (also in CLAUDE.md)

- Slimbook apps hardcode `/usr`. Use store paths for our own deps,
  `/run/current-system/sw/bin` for system tools, and bare command names in
  `.desktop` files the apps copy into `~/.config/autostart`.
- slimbook-service shipped only `.po` translation sources; the build
  compiles them with `msgfmt`.
- For Python plus GObject typelibs, use `makeShellWrapper`, not the
  binary wrapper that wrapGAppsHook4 swaps in for `makeWrapper`. The
  binary wrapper's `argv[0]` breaks `python3.withPackages`.
- NixOS's systemd reads sleep hooks from `/etc/systemd/system-sleep`, not
  from packages, so hooks need `environment.etc`.
- `scripts/update.sh` follows the branch for `-unstable-` versions;
  otherwise slimbook-service would go back to the 1.0.16 tag.
