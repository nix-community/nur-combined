# project-grand-tourer-advanced

The Linux build of [PrimeTimerer/Project-Grand-Tourer-Advanced][upstream], a
native PC port of Gran Turismo 6 (PS3, EU disc BCES01893, update 1.22). The
upstream project is Windows/Direct3D 12 only; `linux-port.patch` adds a Linux
build on ps3recomp's Vulkan RSX backend.

[upstream]: https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced

## What the patch changes

- `CMakeLists.txt` builds the Vulkan RSX backend (`-DPS3RECOMP_RSX_VULKAN=ON`)
  and leaves out the Direct3D 12-only sources: the Dear ImGui D3D12 backend and
  the `/ENTRY` CPU check.
- `<windows.h>` resolves to ps3recomp's POSIX Win32 shim, and
  `gt6_posix_compat.h` supplies the few names the shim does not have.
- The runner's D3D12 backend calls are mapped to the Vulkan backend.
- Windows-only diagnostics (PE image and TEB walks, the foreground-window F12
  capture gate, waitable-timer pacing) are compiled out or answer "not
  available".
- The in-game F2 menu is Dear ImGui on the D3D12 renderer. It is left out on
  Linux and `gt6_linux_menu_stubs.cpp` keeps its settings at their defaults, so
  credit lock, career unlock and PP lock are **not available yet**.
- `ps3recomp-linux-live-draw-stubs.patch` gives non-Windows builds the live
  renderer's globals, which `cellGcmSys.c` and the runner name on every host.

## Game data: full pipeline from disc ISO (default)

By default the build takes the GT6 EU disc ISO (requireFile) and runs the full
recompilation pipeline during the Nix build:

1. **Disc decryption** — `ps3dec` decrypts the ISO with the BCES01893 disc key
   (`F06F68C49FE3A3245FC2316138F8E523`).
2. **SELF extraction** — `7z` extracts `PS3_GAME/USRDIR/EMAIN.SELF` from the
   decrypted ISO.
3. **SELF → ELF** — RPCS3's CLI (`rpcs3 --allow-any-location --decrypt`) decrypts
   the APP-type SELF to `EMAIN.ELF`. RPCS3 carries the SELF decryption keys, so
   no firmware is needed for this step (it prints "Missing Firmware" but succeeds).
4. **Game lift** — `ppu_loader` → `ppu_lifter` → `post_lift` →
   `trainer_post_lift` → `optimize_pdi_leaf` / `optimize_pdi_leaves` produce
   `recompiled/`.
5. **PRX lift** (libsre) is skipped — the build works without it (SPURS tasks
   run in the interpreter). Provide `prx_src/` via `generatedGameData` if you
   want the lifted firmware module.

The pipeline requires a redump-matching ISO. The nix-store ISO (MD5
`b90f58e24f72e460d8c543623cb9247a`) differs from the redump (MD5
`5e871429fa7284de1131d039616d74bb`); the build fails early with a clear message
if the SELF has no valid SCE header.

## Game data: pre-lifted (override)

Pass a directory that holds `recompiled/` and `prx_src/`:

```sh
nix build --impure --expr '
  let f = builtins.getFlake (toString ./.);
  in (f.packages.x86_64-linux.project-grand-tourer-advanced.override {
    generatedGameData = /path/to/lift;
  })'
```

## What is verified

The Linux host sources compile with clang against ps3recomp v0.18.0 plus the
release's `patches/*.patch`. The full pipeline is wired but could not be
completed end-to-end on the build host: the available ISO pressing does not
match the redump (wrong disc key). RPCS3's `--decrypt` CLI was verified to
work on Linux (it decrypts APP-type SELFs without firmware). Runtime (Vulkan
output, input, audio) is unverified.
