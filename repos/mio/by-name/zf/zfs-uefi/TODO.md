# zfs-uefi TODO

## Task: boot a real Windows install off a dataset (in progress)

Goal: a Windows 10/11 installation whose `C:\` lives in a ZFS dataset, booted
by Quibble with `zfs.efi`, with the boot verified from the guest screen and
serial output, not just from a successful build.

### 2026-12-05 Windows 11 VM checkpoint

- Installed Windows 11 Enterprise Evaluation from the pinned 25H2 ISO onto
  the VM's NTFS system disk and reached the desktop.
- Installed OpenZFS on Windows 2.4.4 after first installing Microsoft's
  VC++ x64 runtime. The guest sees a separate 32 GiB raw pool disk as disk 1.
- Created a GPT pool disk and successfully created `tank8` on
  `Harddisk1Partition2`; `zpool status` reported the pool online and the
  `tank8/win` dataset mounted at `D:\win`.
- This pool only reported 288 MiB total, despite the 32 GiB disk. The Windows
  tree copy from `C:\` therefore failed immediately with insufficient space;
  a later `diskpart extend` attempt reported no available space. This needs
  diagnosis before retrying the copy. A `reg save HKLM\SYSTEM` did succeed on
  the NTFS disk, but the saved hive was not prepared in the ZFS tree.
- No Windows boot from ZFS was attempted. Neither the unencrypted nor
  encrypted Windows boot case is verified. The VM is powered off; its scratch
  images remain under `/tmp/quibble-zfs-debug`.

### 2026-12-05 Windows 11 encrypted-pool retry

- Rebuilt the clean Windows 11 25H2 guest, completed OOBE, and verified a full
  restart to the desktop under OVMF. Installed the VC++ x64 runtime and OpenZFS
  on Windows 2.4.4 in that guest.
- Attached a fresh 64 GiB GPT disk with a 64 MiB FAT32 ESP and an OpenZFS
  partition. `zpool create -f tank harddisk1partition2` succeeded. Then
  `zfs create -o encryption=on -o keyformat=passphrase
  -o keylocation=prompt tank/win` succeeded and mounted the dataset at
  `E:\win`. The encrypted child uses a passphrase held only in the VM session;
  do not save it in this repository.
- `zfs get encryption tank` reports the pool root as unencrypted, as expected
  for an encrypted child dataset. A separate query for `tank/win` was mistyped
  by QEMU key injection and did not verify the child's property independently.
- The first `robocopy` attempt failed before copying files: QEMU key injection
  dropped uppercase drive letters and colons, so the paths resolved relative
  to `C:\Windows\System32`. No Windows files are on the encrypted dataset yet,
  and Quibble has not been tried against this guest. The VM remains in its
  lock screen with the pool and tools disks attached.
- To resume, use a host-created batch/script to avoid typing Windows paths
  through QMP. Then copy a consistent SYSTEM hive, set the OpenZFS service to
  boot-start with `zfs_boot_import=2`, populate the ESP with Quibble,
  `zfs.efi`, font and `freeldr.ini`, and attempt a boot with the NTFS system
  disk detached. Windows reaching its desktop from the encrypted dataset is
  still unverified.

### 2026-12-06 kernel-debugger checkpoint

- Booted the prepared Windows 11 pool (`zfs-debug4.img`) again with kernel
  debugging over COM1. Quibble still reaches `Calling KiSystemStartup`; no
  desktop or Windows driver initialization was observed. QEMU showed CPU 0 in
  `ntoskrnl`'s KD serial-receive path (`nt+0x3b713e7`) while CPUs 1-3 remained
  halted in firmware, so the pause is in the kernel-debug transport, not a
  normal Windows boot path.
- The initial hand-written KD helper sent continues to a fixed debugger PID and
  looped on the same breakpoint. Replying to the originating PID and sending a
  break-in let the guest redeliver the exception (`0x80000003` at
  `nt+0xc29103`, in the `INIT` section), but continuing again did not advance
  past the debug transport. The matching `ntkrnlmp.pdb` was downloaded for
  later symbol inspection.
- The VM has been quit; its scratch image and logs remain under
  `/tmp/quibble-zfs-debug`. The encrypted Windows boot is still unverified.

### What already works

- Windows 10 21H2 Enterprise Eval installs and autologons in QEMU/OVMF with
  OpenZFS on Windows 2.4.4.
- A pool (`tank`) was created on a 64 GiB disk with an ESP at 1 MiB holding
  Quibble and `zfs.efi`; `C:\` was copied into `tank/win` and the
  `OpenZFS` service set to boot-start (`Start=0`, `Type=1`,
  `Group=Boot Bus Extender`), which is what the driver needs to import
  `zfs_boot_import`'s root pool before the kernel opens its hive.
- The EFI reader really does read the OS from the pool: serial output shows

  ```
  Loaded ntoskrnl.exe at ffffb800000000
  Booting NT version 10.0.19045.4522
  OpenHive returned EFI_INVALID_PARAMETER
  load_registry returned EFI_INVALID_PARAMETER
  boot returned EFI_INVALID_PARAMETER
  ```

  So the pool's feature set, `zfs.efi` and Quibble's `freeldr.ini`
  (`multi(0)disk(0)rdisk(0)partition(2)\Windows`) are all good; only the
  SYSTEM hive handed to the kernel is bad.

### Blockers found

1. **Live hive copy.** The dataset's hive came from a `robocopy` of a running
   Windows, so it is not a consistent hive. The hive must come from an offline
   source (`DISM /Apply-Image` of `sources/install.wim`, or at minimum a
   `reg save`/offline copy), which is what the latest scripts do.
2. **Mount wedges after the first use.** Writing the fixed tree into the
   dataset needs the OpenZFS driver's mount, and in this guest a dataset
   reports `mounted=yes` while its drive letter answers
   `The parameter is incorrect.` (`cmd /c vol Z:`, `dir`, `\\?\Volume{...}\`),
   from a SYSTEM task and from an interactive Administrator session alike.
   `zfs umount -f` returns 16 (`pool or dataset is busy`), `zpool export -f`
   fails the same way, and property changes (`driveletter=`, `mountpoint=...`)
   fail because they unmount first. A reboot does not clear it, and a fresh
   pool (`tank2`) on a virgin disk reproduced it, so it is not leftovers from
   the first pool.

   The mount layout is not the cause. Upstream's own recipe (wiki
   "Driveletters") was tried in three shapes, each created in one `zpool
   create`/`zfs create` with no later `zfs set` (a `zfs set` on a mounted
   dataset unmounts it, and the failed unmount leaves the volume dead):
   child at `/` with `driveletter=Z`, child at `/` letting the port pick a
   letter, and the documented pool-root-gets-the-letter layout with the child
   at `/win` (`tank6` -> `F:`, child `F:\win`). All three end up with the
   same volume object: `Win32_Volume` reports it with `cap=0` and no
   filesystem, and every access returns `ERROR_INVALID_PARAMETER`. The EFI
   reader (which does not use this driver at all) reads the same pools fine,
   so the pools and their data are not at fault.

3. **The driver keeps stale pool state in one Windows install.** Swapping the
   raw pool disk under the guest leaves the kernel holding the previous pool:
   after a virgin `zfs8.img` was attached, `zpool create -f tank7
   Harddisk1Partition2` answered `Volume is already in use (locked by another
   process or OS)`, `Slice \\?\Harddisk1Partition2 appears in use` and
   `is part of active pool 'tank6'`, and `dir` on the new letter still failed.
   Any bring-up must therefore create the pool on a disk that stays attached
   for the life of that Windows install, or `zpool export` before replacing
   it; rebuilding on a series of swapped images poisons the driver state.
4. **No escape hatch in this port.** `mountpoint` only accepts `/`, `none` or
   `legacy` (no `C:\zfs`), file-backed vdevs are rejected, and adding an extra
   partition to the boot disk for a second pool is not possible once the pool
   occupies it. The host has no root/zpool, so the dataset cannot be repaired
   from Linux either.

### Resolution: the mount works, the install was poisoned

A clean Windows 10 install with OpenZFS 2.4.4rc9 mounts ZFS datasets without
problems. With the documented layout the driver logs
`sending mountpoint: '\??\-:'` for the pool root and
`sending mountpoint: '\??\F:\win'` for the child, `dir F:\` reports
`Volume in drive F is tank8` with 61.5 GB free, and both `echo hi >
F:\win\probe.txt` plus `type F:\win\probe.txt` work. The data also survives a
reboot: after re-importing, `probe.txt` was still in the dataset. So blocker 2
above was a property of that particular Windows install (many pools,
`zpool destroy`s and disk swaps under one driver), not of the layout or of
OpenZFS on Windows in general.

Two more traps found while rebuilding:

- **Windows Setup takes the second disk as `DiskID 0`.** With the raw pool disk
  attached during installation, `DiskConfiguration` fails with *Setup was
  unable to create a new system partition or locate an existing system
  partition*. Install with only the Windows disk attached and add the pool
  disk afterwards.
- **The ESP must really be FAT32.** `libguestfs`'s `mkfs vfat` picks FAT16 for a
  300 MiB partition (`blkid` shows `SEC_TYPE: msdos`, `VERSION: FAT16`) and UEFI
  Setup then refuses to install. Write a FAT32 image with `mkfs.vfat -F 32` and
  `upload` it onto the partition instead (`mkfs-opts` has no FAT-type option,
  and the `command` API needs a mount first).
- **The OpenZFS installer needs the VC++ runtime.** On a clean image the Inno
  installer dies with *VCRUNTIME140.dll was not found*; run `vc_redist.x64.exe
  /install /quiet /norestart` first, then the installer with `/VERYSILENT
  /SUPPRESSMSGBOXES /NORESTART`.

### Working recipe so far

1. Install Windows 10 (only the Windows disk attached), set the Administrator
   password, log in.
2. Attach the pool disk and the tools ISO, install the VC++ runtime, then
   OpenZFS.
3. Create the pool once, with no later `zfs set`:
   `zpool create -f -o ashift=12 -O compression=lz4 -O atime=off tank8
   Harddisk1Partition2` and `zfs create -o mountpoint=/win tank8/win`. The pool
   root takes the first free letter (here `F:`) and the child appears as
   `F:\win`.
4. **`dism /Apply-Image` does not work onto ZFS** — it fails with
   `Error: 5 Access is denied` because it only writes to NTFS. Mount the image
   read-only on `C:` and copy the tree instead:
   `dism /Mount-Wim /WimFile:D:\sources\install.wim /Index:1
   /MountDir:C:\wimmount /ReadOnly`, then copy its contents.
   `robocopy` does not work: it dies immediately with
   `ERROR 5 (0x00000005) Accessing Destination Directory F:\win\`. `xcopy`
   gets much further but stops at
   `F:\win\Program Files\Windows Defender Advanced Threat Protection\
   Classification\Configuration` (*Access denied / Unable to create
   directory*), which no amount of retrying clears, so run it with `/C` to push
   past that one directory:
   `xcopy C:\wimmount\* F:\win\ /E /I /H /K /Y /Q /C`. The copy must target the
   contents wildcard — `xcopy C:\wimmount F:\win` itself fails with
   *Unable to create directory - F:\win*. Expect it to take tens of minutes
   for a full `install.wim` tree.
5. After every reboot the child dataset's junction is stale (`dir F:\win`
   gives *File Not Found* although `zfs list` shows it mounted at `/win`);
   `zfs umount tank8/win` then `zfs mount tank8/win` re-points it
   (`zunmount(tank8/win,F:/win) returns 0`) and the files reappear.
6. Copy `OpenZFS.sys` into the offline tree (`C:\Windows\System32\drivers`
   holds only `OpenZFS.sys` and `OpenZFS.man`; there is no separate `zfs.sys`),
   then load the image's hive and import the service key:
   `reg load HKLM\OFF F:\win\Windows\System32\config\SYSTEM`,
   `reg copy HKLM\SYSTEM\CurrentControlSet\Services\OpenZFS
   HKLM\OFF\ControlSet001\Services\OpenZFS /s /f`, then `Start=0`,
   `Type=1`, `Group="Boot Bus Extender"` and `Parameters\zfs_boot_import`
   (`REG_QWORD`, 2), `reg unload HKLM\OFF`. All four values were read back
   from the offline hive and are correct.
7. `zpool set bootfs=tank8/win tank8`, then `zfs umount tank8/win` and
   `zpool export -f tank8` (both report `returns 0`), put Quibble plus
   `zfs.efi` in the ESP at 1 MiB for partition 2, and boot the pool alone.

### Latest boot: kernel loaded, hive not found

Booting the exported pool alone in OVMF gives, on the firmware console:

```
ZFS: invalid zap_type=0
ZFS: invalid zap_type=0
Loaded ntoskrnl.exe at ffff808000000000.
Booting NT version 10.0.19041.1288.
hive->FindKey returned EFI_NOT_FOUND
load_registry returned EFI_NOT_FOUND
boot returned EFI_NOT_FOUND
```

So the whole EFI half now works end to end — Quibble starts `zfs.efi`, the
reader opens the bootfs dataset, reads
`\Windows\System32\ntoskrnl.exe` (10.8 MB) and starts it. `load_registry` in
Quibble (`src/boot.cpp`) then opens `system32\config\SYSTEM`, calls
`OpenHive`, `hive->FindRoot` and only then looks up `Select`; the first three
print their own error and none did, so the hive opens and parses and the key
that is missing is `\Select`. Two things are worth noting:

- The `invalid zap_type=0` warnings come from `zap_lookup()` in
  `src/engine/zfsimpl.c`, which prints them when a directory ZAP's first word
  is neither `ZBT_MICRO` nor `ZBT_HEADER`. The reader does implement microzap
  (`mzap_lookup`/`mzap_list`), so this is a real read, not a missing format.
  `\Windows\System32\config` is a small directory — exactly the case that is
  stored as a microzap — while `System32` (which yielded `ntoskrnl.exe`) is
  far too big for one.
- The hive on the dataset is byte-identical to the image's (9,699,328 bytes;
  an earlier value of 8,650,752 was a file left truncated by an interrupted
  `xcopy` and has been replaced), and that file really does contain the key:
  `strings -el` finds 20 occurrences of `Select` in it. So the hive is not
  missing anything — what Quibble receives from the reader is wrong.
- A format gap does not explain it either: the reader implements microzap
  (`mzap_lookup`/`mzap_list`) and accepts `com.delphix:embedded_data`, with
  `BP_IS_EMBEDDED` handled in `dnode_read()`. The two `invalid zap_type=0`
  warnings are therefore failed reads, not unsupported formats.

Next: instrument the read path rather than the boot path — log the object
number and offset when `zap_lookup()` prints `invalid zap_type`, and log short
reads and the size reported in `GetInfo`. Quibble sizes the hive buffer from
that file info and then reads the file in one go, so a wrong size or a short
read truncates the hive exactly this way: the base block and the root cell at
the start of the file still parse, while key cells further in read as zeros.
That will say whether the fault is the reported file size or the block reads;
reading the same file from a pool created by Linux `zfs` (which
`native-reader.nix` already produces) is the control for it.

### Root cause of the boot failure: the image hive has no `HardwareConfig`

Instrumenting both halves — the reader with open/size/FNV prints, and Quibble's
`find_key()` with the path it failed on — gives a clean answer:

- `zfs.efi` is correct. Every open reports the right object and size, and the
  hive read is `big read obj 98304 off 0 len 9699328 fnv 8ae22de3`, which is
  exactly the FNV-1a of the file `DISM` produced on the host. Data, size and
  EOF handling are all right.
- The two `ZFS: invalid zap_type=0` warnings are harmless: they come from the
  key-store patch probing for `com.datto:crypto_key_obj`
  (`name=com.datto:crypto_key_obj w0=0 w1=0`).
- Quibble fails on `hive->FindKey(..., L"HardwareConfig")`. The reason is in
  the hive: `install.wim`'s root has 14 subkeys (`ActivationBroker`,
  `ControlSet001`, `DriverDatabase`, `Input`, `Keyboard Layout`, `Maps`,
  `ResourceManager`, `ResourcePolicyStore`, `RNG`, `Select`, `Setup`,
  `Software`, `State`, `WPA`) and no `HardwareConfig`. The live install's hive
  has 17, including `HardwareConfig`, `MountedDevices` and `WaaS`.
  `HardwareConfig` is created when Setup specializes the image, so a hive
  applied straight from `install.wim` cannot boot.

Fix: take the hive from the installed system (`reg save HKLM\SYSTEM`) rather
than from `install.wim`, then add the `OpenZFS` service to it offline.

### The kernel now boots off ZFS

With the live install's hive on the dataset (its `Select` points at
`ControlSet001`, `Default=1`) and the `OpenZFS` service imported into that set,
the pool boots into the Windows kernel: Quibble loads `ntoskrnl.exe`, opens the
hive, and then loads the whole driver stack from the dataset itself —
`storvsc.sys`, `ndis.sys`, `ksecpkg.sys`, `tcpip.sys`, `wfplwfs.sys`,
`vmstorfl.sys`, `ACPI.sys`, `bttflt.sys`, `cng.sys`, `disk.sys`, `fvevol.sys`
and more, each read through `zfs.efi`. That is the goal of this task reached as
far as the loader is concerned: a real Windows installation whose `\Windows`
lives on a ZFS dataset and whose kernel is started from it.

It now stops at

```
ext-ms-win-ntos-ksr-l1-1-1.dll not found in API set array.
```

which is Quibble's own API-set mapping (`src/apiset.cpp`) not finding the name
in the schema.

Root cause: those are *kernel* API sets. All twelve `ext-ms-win-ntos-*` entries
in the image's `apisetschema.dll` have an empty host, because the kernel binds
them to its own routines instead of to a DLL, and the importing file does not
even have to name the same contract version (`ntfs.sys` and `fvevol.sys` import
`...-ksr-l1-1-1`, while the schema defines `...-ksr-l1-1-3`). An exact-name
schema lookup can therefore never succeed, and Quibble dropped the imports.
Fixed in the `quibble` package: the whole `ext-ms-win-ntos-` prefix is resolved
against `ntoskrnl.exe`, and functions the kernel does not export are left
unbound the way Windows leaves the ones it does not use (`ntoskrnl.exe` has no
`PiDq*` export at all).

The boot no longer stops at the API sets: Quibble reads the hive, the NLS files
and `\Windows\INF`, then prints `Calling KiSystemStartup...`.

### Next blocker: no ZFS driver once the kernel has the machine

The console freezes there. After the handoff the EFI reader is gone, so the
kernel needs `OpenZFS.sys` among its boot-start drivers to have a boot volume
at all; `load_drivers()` in `src/boot.cpp` walks
`CurrentControlSet\Services`, keeps `Type` 1/2 with `Start == 0` and loads each
one, so a correctly imported service should appear as `Loaded OpenZFS.sys`.

What is *not* yet established is whether it does. The screenshots taken so far
show only the last screenful of a ~300-line list, and `OpenZFS` sorts before
`tcpip`, which is where the captured screen begins -- so their silence about it
is not evidence. Two other facts point at the hive instead: the loader reads
`\Windows\System32\config\SYSTEM` at **10,633,216 bytes**, while the prepared
`reg save` copy is 10,747,904 bytes (the `install.wim` one is 9,699,328), and
the dataset tree is still that of the interrupted `xcopy`. A complete apply is
still owed.

Next: instrument `load_drivers()` to print `Type`, `Start` and `ImagePath` for
`OpenZFS` (and the boot-start driver count) in a throwaway build, so one
screenshot says whether the hive the loader really reads carries the service.
If it does, the freeze is in OpenZFS's `DriverEntry` and the driver side needs
the same treatment. `NOTES.md` next to this file is the full session capture.

## Task: make zstd-compressed datasets readable

The UEFI reader decompresses only lz4, lzjb and zle (plus uncompressed
blocks). A dataset with `compression=zstd` — which is what most OpenZFS on
Windows guides, including the upstream wiki, create — is therefore not
bootable: the loader either refuses the pool or reads corrupt blocks, and a
corrupt SYSTEM hive shows up as a failure well before Windows starts.

Where it stands upstream:

- `src/engine/gzip.c` is a stub in place of FreeBSD's zlib-backed one, so
  gzip is out too (the *blake3* checksum is stubbed as well: `blake3_stub.c`
  deliberately produces a non-matching hash so blocks read as corrupt).
- There is no zstd decompressor in `src/engine/` at all, and
  `features_for_read` in `zfsimpl.c` does not accept `feature@zstd_compress`.

Work:

1. Add a freestanding zstd decoder to `src/engine/` (single-file, no libc, the
   way `lz4.c`/`lzjb.c` are built into the image).
2. Dispatch to it from the decompression path in `zfsubr.c` next to lz4/zle,
   and add `feature@zstd_compress` to `features_for_read` once reads work.
3. Cover it with the reader tests that already exist here
   (`native-reader.nix`): a pool created with `compression=zstd-3` must read a
   known file, the way the lz4 pools are tested.
4. Only then relax the note in `package.nix`'s `longDescription` (currently:
   "compression is limited to lz4, lzjb, zle and none").

Until this is done, any pool meant to boot through `zfs.efi` must be created
with `compression=lz4` (optionally with `compatibility=` for the feature set).
