# Windows-on-ZFS boot experiment — session capture

State as of 2026-11-30, after commit `e1577a78` (the quibble API-set fix).
`TODO.md` keeps the findings; this file is the resumable snapshot: what is
proven, what is still open, and the exact host artifacts and commands.

## Goal

A real Windows 10 installation whose `\Windows` lives on a ZFS dataset, booted
by `zfs.efi` + quibble on a machine with no other disk, verified from the guest
framebuffer — not from a successful build.

## Where it stands

Reached and photographed:

```
Loaded ntoskrnl.exe at ffff808000000000.
Booting NT version 10.0.19041.1288.
...[~300 images loaded, each read through zfs.efi]...
Ignoring unresolved kernel API set import.
Unable to resolve function: PiDq QueryProcessParameterOverrides   (and ~40 more)
Booting Windows ...
Paging enabled.
Calling KiSystemStartup ...
```

The console then freezes with no further output. So: the loader half works end
to end (ZFS read, hive, driver stack, kernel handoff), and the remaining
problem is on the Windows-kernel side of the handoff.

## Components

| Piece | Version / identity |
| --- | --- |
| Windows | 10 21H2 Enterprise Eval (`win10-21h2.iso`), kernel 10.0.19041.1288 |
| ZFS on Windows | OpenZFS 2.4.4rc9 |
| ZFS EFI reader | `zfs-uefi` from this repo (`drivers/zfs.efi`) |
| Loader | `quibble` 20230328-unstable-2024-06-23, rev `7402412537678e46f40613a7a4a73644a2d0f68c` |
| Firmware | OVMF 202608 (`/nix/store/3z154ki9ifcfsn4q0663akwysl1gy28y-OVMF-202608-fd/FV`) |
| Pool / dataset | `tank8` / `tank8/win`, `compression=lz4`, `bootfs=tank8/win` |

Disks: disk 0 = `win10.qcow2` (the installer/repair guest), disk 1 =
`zfs8.img` (raw 64 GiB: p1 ESP 64 MiB at 1 MiB, p2 the pool). The boot test
puts only disk 1 (as IDE index 1) in front of OVMF, so there is no NTFS volume
the loader could fall back to.

ESP contents: `\EFI\BOOT\BOOTX64.EFI` (quibble), `\drivers\zfs.efi`,
`\drivers\ntfs.efi`, `\font.ttf`, `\freeldr.ini` with
`multi(0)disk(0)rdisk(0)partition(2)\Windows`.

## Root causes found and fixed

1. **Wrong hive.** `install.wim`'s SYSTEM hive has 14 root keys and no
   `HardwareConfig` (Setup creates it), so quibble aborted at
   `hive->FindKey(HardwareConfig)`. Fixed by putting a `reg save HKLM\SYSTEM`
   of the installed system on the dataset, with `Select` at `ControlSet001`
   (`Current=1`, `Default=1`), plus the `OpenZFS` service imported into that
   set (`Start=0`, `Type=1`, `Group="Boot Bus Extender"`,
   `Parameters\zfs_boot_import` = QWORD 2).
2. **Kernel API sets.** `ntfs.sys`/`fvevol.sys` import
   `ext-ms-win-ntos-ksr-l1-1-1`; the image's `apisetschema.dll`
   (128,312 B, 890 entries) defines only `...-ksr-l1-1-3`, and all twelve
   `ext-ms-win-ntos-*` entries have an **empty host** (the kernel binds them
   itself). Quibble's exact-name lookup failed and it dropped the imports.
   Fixed in-repo in `by-name/qu/quibble/apisets.patch`: map the whole
   `ext-ms-win-ntos-` prefix to `ntoskrnl.exe`, and tolerate a function the
   kernel does not export (`ntoskrnl.exe` has 3085 exports and no `PiDq*`).

`zfs.efi` was cleared of suspicion: `big read obj 98304 off 0 len 9699328
fnv 8ae22de3` matches the host's FNV-1a of the file DISM produced.

## Open question: what happens at `KiSystemStartup`

The screen stops at the handoff. Candidate causes, in order:

1. **The kernel has no boot volume driver.** After the handoff the EFI reader
   is gone; the kernel needs `OpenZFS.sys` among its boot-start drivers.
   `load_drivers()` in quibble walks
   `CurrentControlSet\Services`, keeps `Type` 1/2 with `Start == 0`, and
   `add_image()`s each one, so a correctly imported service *should* appear as
   `Loaded OpenZFS.sys`.
2. **The hive on the dataset is not the hive that was prepared.** The loader
   read `\Windows\System32\config\SYSTEM` at **10,633,216 bytes**, but
   `/tmp/SYSTEM.hive` (the `reg save` copy) is **10,747,904 bytes**, and
   `/tmp/STAGE_SYSTEM.hive` (from `install.wim`) is 9,699,328. The on-disk copy
   is therefore a third size — possibly a truncated or stale `xcopy` result.
   `strings -el /tmp/SYSTEM.hive | grep -ci openzfs` returns 83, so the saved
   hive does have the service; whether the dataset's copy does is unknown.
3. **It is loaded and hangs in `DriverEntry`**, or faults before any text can
   be drawn.

Do not trust "OpenZFS.sys is not in the loaded list": the visible screenshots
are only the last screenful of a ~300-line list, and `OpenZFS` sorts before
`tcpip`, which is where `t6.png` starts. That claim in an earlier draft of
`TODO.md` was over-read and has been corrected there.

## Next steps

1. Instrument `load_drivers()` in a throwaway build (do not commit): for
   `OpenZFS`, print `Type`, `Start`, `ImagePath` and the resulting dir/file,
   and print the boot-start driver count. One screenshot then settles whether
   the hive the loader really reads has the service and where it sorts.
2. If the service is missing from the dataset's hive: re-copy the prepared
   hive (`/tmp/SYSTEM.hive`) into the tree, or re-run the `reg load/copy/add`
   sequence from `/tmp/win10zfs/finish.sh` after verifying the dataset copy's
   size matches the host file byte for byte.
3. If it is loaded: the freeze is in OpenZFS's `DriverEntry` (pool import at
   boot) — instrument the driver side, or boot with `zfs_boot_import` removed
   to see whether the kernel gets further without it.
4. Finish the tree. It is still the artifact of an interrupted `xcopy`
   (`Access denied` on a Defender ATP config directory); a complete
   DISM-apply-then-copy is still owed before any success is declared.

## Host artifacts (scratch, not in the repo)

`/tmp/win10zfs`:

| File | Purpose |
| --- | --- |
| `esp.img` | FAT ESP image that gets `dd`'d onto `zfs8.img` at 1 MiB |
| `run-boot.sh` | copies the ESP, boots `zfs8.img` alone, `serial-boot.log`, `qmp-boot.sock` |
| `run-apply.sh`, `run-inst*.sh`, `run-fix.sh`, `run-post.sh` | guest runs for install / repair / post-copy |
| `finish.sh <sock> stage1\|stage2` | types the OpenZFS service import and `bootfs`/export commands into the guest |
| `qmp.py <sock> shot <png>\|key\|type\|quit` | screendump and input over QMP |
| `qtype.py`, `combo.py`, `click.py` | keyboard helpers for the guest |
| `win10.qcow2`, `zfs8.img` | installer guest disk, ZFS pool image |
| `*.png` | boot evidence: `t6`/`t7` (kernel handoff), `u1`–`u3` (start of the last boot), earlier `a*`/`b*`/`c*`/`boot*` |

`/tmp/wimchk`: `sources/install.wim` (4,420,511,915 B) and extracted
`x/`, `x2/` (System32), `x3/ntoskrnl.exe`; wimlib-imagex at
`/nix/store/3146pjzkf711v0g7az8nlngfzyrfli9f-wimlib-1.14.5/bin/wimlib-imagex`.

Hives: `/tmp/SYSTEM.hive` (live `reg save`), `/tmp/STAGE_SYSTEM.hive`
(`install.wim`), `/tmp/SYSTEM-hw.hive`, `/tmp/check-hw.hive`;
`/tmp/hivekeys.py` lists a hive's root subkeys.

`/tmp/quibble-src`: clean pinned source. `/tmp/qp`: the `a/`→`b/` tree used to
generate `apisets.patch` (`diff -u a/src/... b/src/...`, paths must carry
`src/` or `patch -p1` skips the hunks).

## Recipe to reproduce a boot

```sh
cd /home/dev/Documents/nurpkgs2
out=$(nix build .#quibble --no-link --print-out-paths | grep -E '^/nix/store' | tail -1)
cd /tmp/win10zfs
mcopy -o -i esp.img "$out/share/quibble/quibble.efi" ::/EFI/BOOT/BOOTX64.EFI
pkill -f 'qemu-system-x86[_-]64'; sleep 2      # zfs8.img takes an exclusive lock
sh run-boot.sh
sleep 80 && python3 qmp.py qmp-boot.sock shot t.png
python3 qmp.py qmp-boot.sock quit
```

Console output goes to the framebuffer only; the serial log holds just
`BdsDxe: starting Boot0002 ...`. Driver loading is over within ~10 s, so to see
the start of the list take screenshots at 2–4 s, not 12 s.

## Verification log

- `nix build .#quibble` passes with `apisets.patch` applied (store path
  `j4k7m09alhvj6vhdssl74ljhfr2cqan5-quibble-x86_64-w64-mingw32-…`).
- Boot with that build: two
  `Using ntoskrnl.exe instead of ext-ms-win-ntos-ksr-l1-1-1.dll` lines at the
  expected points, ~30 more images loaded after `fvevol.sys`, hive + NLS +
  `\Windows\INF` read, `Calling KiSystemStartup`.
- Not verified: anything in Windows after the handoff; the completeness of the
  dataset tree; whether `OpenZFS.sys` is loaded.

## Session log

Chronology of the experiment, so the next session knows what was already ruled
out. Everything below is either committed or in the host artifacts above.

**2026-11-28 — install side.** Windows 10 21H2 Enterprise Eval installed in
`win10.qcow2` from `win10-21h2.iso` with `autounattend.xml`; OpenZFS on Windows
2.4.4rc9 installed and a `tank8` pool created on `zfs8.img` (ESP at 1 MiB,
pool in partition 2). First ZFS datasets mounted from a real Windows guest.

**2026-11-29 — boot side.**
- First host-side extraction of `install.wim` (wimlib), `zfs.efi` pinned and
  built, ESP assembled with quibble + `zfs.efi` + `freeldr.ini`.
- Boot stopped at `hive->FindKey returned EFI_NOT_FOUND`; instrumented reader
  and loader in throwaway builds, proved the reader byte-exact
  (`big read obj 98304 off 0 len 9699328 fnv 8ae22de3`) and the hive itself
  guilty: `install.wim`'s root has no `HardwareConfig`.
- Replaced it with `reg save HKLM\SYSTEM` from the installed system, imported
  the `OpenZFS` service (`Start=0`, `Type=1`, `Boot Bus Extender`,
  `zfs_boot_import=2`), `zpool set bootfs=tank8/win`, exported.
- Next stop: `ext-ms-win-ntos-ksr-l1-1-1.dll not found in API set array`.
  Extracted `apisetschema.dll`, found all twelve `ext-ms-win-ntos-*` entries
  have empty hosts and only `...-ksr-l1-1-3` exists while `ntfs.sys` and
  `fvevol.sys` import `...-ksr-l1-1-1`; parsed `ntoskrnl.exe` (3085 exports, no
  `PiDq*`).
- Wrote the repo-local fix `by-name/qu/quibble/apisets.patch`, built it, and
  booted it: ~30 more images load past `fvevol.sys`, the hive, NLS files and
  `\Windows\INF` are read, and the loader prints `Calling KiSystemStartup`.
  Committed and pushed as `e1577a78`.
- Kernel then hangs. Wrote up the state, found the hive-size discrepancy
  (10,633,216 B on disk vs 10,747,904 B prepared), and corrected an earlier
  over-read claim about `OpenZFS.sys`; pushed as `cd5e9dda`.

**2026-11-30 — capture and shutdown.** This file added; `TODO.md` aligned with
it. Work is committed, the tree is clean and no VM holds the disk images.

Shutdown note: the machine could not be powered off from this session.
`sudo` is unusable (`must be owned by uid 0 and have the setuid bit set`),
`systemctl poweroff` and `login1.PowerOff` are refused with
`InteractiveAuthorizationRequired`, and `pkexec` has no controlling terminal.
Power the machine off manually; nothing needs to be finished first.

