# Quibble: pending work

There is one `quibble` package for the base loader, Windows 11 24H2 support,
the freestanding runtime, and the bundled `zfs.efi` driver. The driver remains
independently packaged as `zfs-uefi`, where its encryption changes and reader
tests live.

## 1. Boot a real Windows installation from ZFS

- [ ] Resume the Windows 10 guest experiment documented in
      `../../zf/zfs-uefi/TODO.md` (the notes currently live beside that package).
- [ ] Confirm the SYSTEM hive contains `OpenZFS` as a boot-start driver and
      determine whether Quibble loads `OpenZFS.sys` before the kernel handoff.
- [ ] Test the Hyper-V hypercall fix and Windows 11 24H2 changes in the real
      guest, then continue debugging the first post-handoff failure.

The OVMF package check verifies the loader menu. The encrypted EFI boot check
proves that the bundled driver unlocks and reads a Windows kernel from an
encrypted pool; neither check boots a Windows kernel through to its desktop.

## 2. ZFS reader gaps

- [ ] Add zstd decompression and a `compression=zstd-3` reader fixture.
- [ ] Add gzip support and a matching reader fixture.
- [ ] Add BLAKE3 checksums; the current stub rejects those blocks.
- [ ] Consider AES-256-CCM, encrypted ZIL, local objset MAC verification,
      key format version 0, and keyfile loading after the real Windows boot
      works.

## 3. Upstream patch set

Quibble stays based on `maharmstone/quibble` master. The Hyper-V and Windows 11
24H2 changes are fetched at pinned revisions and hashes. The upstream PR that
adds a `zfs-efi` submodule is not used: `quibble` installs the separately built
`zfs-uefi` output so its local encryption support and build fixes stay in use.
