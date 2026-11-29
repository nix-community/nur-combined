# Redrix coreboot firmware

Build the pinned `my` branch of `codgician/coreboot`:

```sh
nix build .#redrix-coreboot
```

The package uses the fork's `configs/adl/config.redrix.uefi`, which carries the
measured boot, Cr50 TPM and memory bin settings below, the MrChromebox EDK2 UEFI
payload from `codgician/edk2:my-mrchromebox`, and the pinned coreboot toolchain
from Nixpkgs. It embeds `redrix-ec`'s `ec.RW.flat` instead of the EC image in
MrChromebox's blob repository. Firmware version strings
follow the Nix package version exactly through upstream's
`KERNELVERSION` build option. Package versions use
`<coreboot release>-unstable.<distance>-g<commit12>`, omitting
`-unstable.<distance>` at an exact release. The release is the nearest reachable
numeric coreboot tag from upstream, and the hash identifies the exact fork pin.
MrChromebox's `next` branch does not descend from its `MrChromebox-*` release
tags, so those releases cannot describe this branch's ancestry.

The payload's EFI ACPI reclaim memory bin is raised from 25 to 64 pages.
coreboot's ACPI tables already fill the default bin, so EDK2 otherwise places
any further ACPI reclaim allocation at a boot-dependent address. That changes
the firmware e820 map between boots, and Linux then rejects hibernation images
as `Hibernate inconsistent memory map detected!`. For the same reason the ACPI
NVS bin is raised from 4 to 32 pages to hold EDK2's TCG2 event log and final
events table.

coreboot measured boot is enabled. coreboot extends PCR 2 (SHA-256 bank only)
with the FMAP, its bootblock and stages, each CBFS file it loads and the EDK2
payload, and records every event in a TPM 2.0 event log. The flash regions
holding UEFI variables, VPD and memory training data are not measured. CBFS
device data that `redrix-flash` preserves, such as the HWID, is measured, so
PCR 2 depends on the device as well as this ROM. Any firmware change changes it.

EDK2 continues the measurements through the Cr50 on I2C bus 1, in the same
SHA-256 bank. It imports coreboot's event log, so the operating system receives
one TPM 2.0 event log covering coreboot and the payload. Its TCG2 driver
measures the UEFI images it loads (PCR 4, option ROMs PCR 2), the boot disk's
GPT (PCR 5) and the Secure Boot configuration (PCR 7). If the TPM cannot be
reached at startup, EDK2 provides no TCG2 protocol and measures nothing. PCR 2
identifies the firmware, not the boot path: binding to it alone does not
prevent another operating system from unsealing.

`result/share/firmware/redrix-coreboot/` contains `coreboot.rom`,
`UEFIPAYLOAD.fd`, the resolved `coreboot.config`, the CBFS listing, exact source
pins, package and firmware versions, the embedded EC source revision and firmware
version, and SHA-256 checksums. The build checks
the 32 MiB ROM size, Redrix/UEFI and measured boot configuration, payload
presence, embedded EC bytes and hash, and the generated coreboot version. It
does not establish that the firmware boots on hardware.

The ROM includes the descriptor, Intel ME, FSP, and microcode selected by
upstream. This is a generic build, not a backup of a particular machine's
flash or device-specific data. Building or installing the package does not
flash a device.

Update the source pins with:

```sh
nix develop -c .github/scripts/run_updater.sh redrix-coreboot
```

The shell updater uses `nix-update` to follow `codgician/coreboot:my`, including
all submodules through `fetchFromGitHub`. It resolves the package version from
that exact commit and upstream release tags, then reads the MrChromebox EDK2
branch selected by that source. It pins the current `codgician/edk2:my-mrchromebox`
commit only if forkit composed it from that branch, then `nix-update` refreshes
the payload hash and submodules. If any step fails, it restores the original pins
and version. The build also checks that the pinned EDK2 branch matches the
resolved coreboot configuration.

All build inputs are pinned; the firmware build does not fetch moving branches
or access the network. Compiler and other Nixpkgs dependencies advance through
`flake.lock`.

Update `redrix-ec` separately to advance the embedded EC firmware. Both packages
are discovered automatically by the NUR package set and update pipeline.
