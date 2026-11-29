# zfs-uefi TODO

## Task: boot a real Windows install off a dataset (in progress)

Goal: a Windows 10/11 installation whose `C:\` lives in a ZFS dataset, booted
by Quibble with `zfs.efi`, with the boot verified from the guest screen and
serial output, not just from a successful build.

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

### Next steps, in order

1. **Start from a clean Windows install** (the current qcow2 has been through
   several pools, `zpool destroy`s and disk swaps, and its driver now reports
   volumes that cannot be opened at all). Install Windows 10/11 once, install
   OpenZFS 2.4.4rc9, attach one ZFS disk and leave it attached.
2. On that install, create the pool in a single command with the documented
   layout — pool root gets the drive letter, `zfs create -o mountpoint=/win`
   for the Windows tree — then immediately `dism /Apply-Image` the install.wim
   into `<letter>:\win` and check the mount before anything else. Do not run
   `zfs set` on a mounted dataset, and do not swap the pool disk afterwards.
3. If the mount is still unusable on a fresh install, that is a reproducible
   OpenZFS-on-Windows bug worth filing upstream (volume opens with
   `ERROR_INVALID_PARAMETER`, `zunmount` EBUSY), and the remaining route is to
   write the dataset with Linux OpenZFS — import the pool in a ZFS-capable
   live image, apply the image there, fix the hive with `chntpw`/`reged`, then
   `zpool export` and boot it with Quibble.
4. Once Windows boots, record the working steps here and turn them into a VM
   test next to the existing reader tests.

### Working notes on the boot path itself

- `zfs.efi` is read-only and independent of the Windows driver: it opens the
  bootfs dataset, reads `ntoskrnl.exe` and hands control to Quibble. So the
  other half of this task (pool readable, kernel loaded) is already proven and
  does not depend on Windows being able to mount anything.
- The hive it fails on is `\Windows\System32\config\SYSTEM` of the bootfs
  dataset. That hive must come from an offline image (`DISM /Apply-Image`,
  which also avoids WinSxS hardlink inflation) rather than a `robocopy` of a
  running install.
- The offline hive needs `Services\OpenZFS` copied in from the live driver's
  key with `Start=0` (boot-start) and `zfs_boot_import` (`REG_QWORD`) set, and
  the `OpenZFS`/`zfs` `.sys` files copied beside it, or the kernel cannot open
  its own boot volume once it starts.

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
