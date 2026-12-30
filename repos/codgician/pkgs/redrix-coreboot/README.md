# Redrix coreboot firmware

Build the pinned `MrChromebox-2612` release branch of `MrChromebox/coreboot`:

```sh
nix build .#redrix-coreboot
```

The package uses upstream's `configs/adl/config.redrix.uefi` with the memory bin
settings below, a pinned commit of the MrChromebox EDK2 UEFI payload, and the
pinned coreboot toolchain from Nixpkgs. It embeds `redrix-ec`'s `ec.RW.flat`
instead of the EC image in MrChromebox's blob repository. The two belong
together: this coreboot wakes from the EC's dedicated PCH wake pin, which
`redrix-ec` drives. Firmware version strings follow the Nix package version
exactly through upstream's `KERNELVERSION` build option. Package versions use
`<coreboot release>-unstable.<distance>-g<commit12>`, omitting
`-unstable.<distance>` at an exact release. The release is the nearest reachable
numeric coreboot tag, and the hash identifies the exact commit.

The payload's EFI ACPI reclaim memory bin is raised from 25 to 64 pages.
coreboot's ACPI tables already fill the default bin, so EDK2 otherwise places
any further ACPI reclaim allocation at a boot-dependent address. That changes
the firmware e820 map between boots, and Linux then rejects hibernation images
as `Hibernate inconsistent memory map detected!`. For the same reason the ACPI
NVS bin is raised from 4 to 32 pages to hold EDK2's TCG2 event log and final
events table.

One patch changes upstream's board code. It leaves `GPP_D9` and `GPP_D10`, the
USB4 sideband pads of the right USB-C port, unlocked like those of the left
port. Since 26.12 FSP-S keeps coreboot's pad locks. If these two are locked, a
reboot leaves them in GPIO mode, and the right port gets no USB4 or Thunderbolt
link until the next full power-off. The locks outlive a flash too, so power off
once after replacing a 26.12 build without this patch. Drop the patch when it
stops applying because upstream has unlocked them.

coreboot measured boot is enabled. coreboot extends PCR 2 (SHA-256 bank only)
with the FMAP, its bootblock and stages, each CBFS file it loads and the EDK2
payload, and records every event in a TPM 2.0 event log. The flash regions
holding UEFI variables, VPD and memory training data are not measured. CBFS
device data that `redrix-flash` preserves, such as the HWID, is measured, so
PCR 2 depends on the device as well as this ROM. Any firmware change changes it.

EDK2 continues the measurements through the Cr50, in the same SHA-256 bank. It
imports coreboot's event log, so the operating system receives one TPM 2.0 event
log covering coreboot and the payload. It measures the Secure Boot configuration
(PCR 7), but neither the boot loader (PCR 4) nor the boot disk's GPT (PCR 5).
PCR 2 identifies the firmware, not the boot path: binding to it alone does not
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

The shell updater uses `nix-update` to follow `MrChromebox-2612`, including all
submodules through `fetchFromGitHub`, and resolves the package version from that
exact commit and the coreboot release tags. If any step fails, it restores the
original pin and version. Moving to a newer release branch is a manual change of
`branch` in `update.sh`.

The EDK2 pin never moves on its own. It is one commit newer than the one
coreboot selects, to include a TPM fix that Linux needs. The commit after it lets
firmware setup and the operating system turn measured boot off. When coreboot
selects another EDK2 commit, the updater stops: review what that commit changes,
then update the pin in `default.nix` and `reviewed_edk2` in `update.sh`.

All build inputs are pinned; the firmware build does not fetch moving branches
or access the network. Compiler and other Nixpkgs dependencies advance through
`flake.lock`.

Update `redrix-ec` separately to advance the embedded EC firmware. Both packages
are discovered automatically by the NUR package set and update pipeline.
