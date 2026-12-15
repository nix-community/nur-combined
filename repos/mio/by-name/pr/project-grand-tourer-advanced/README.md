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
- `main-posix-paths.patch` builds the port's folder paths with the host's
  separator (upstream writes `\` everywhere) and, with no argument, looks for
  `game/EMAIN.ELF` in the launch directory first, because the exe's own folder
  is a read-only store path under Nix. An ELF path as first argument still
  selects that file's folder.

## Game data: full pipeline from disc dump (default)

By default the build takes `gt6bces01893` (EU disc dump with official update
1.22 overlaid onto `EMAIN.SELF`) and runs the lift pipeline during the Nix
build:

1. **Locate `EMAIN.SELF`** — from the dump directory, or (if `gameFiles` is an
   ISO) extract it with `7z`.
2. **SELF → ELF** — RPCS3's CLI (`rpcs3 --decrypt`) decrypts the APP-type SELF
   to `EMAIN.ELF`. RPCS3 carries the SELF decryption keys, so no firmware is
   needed for this step (it prints "Missing Firmware" but succeeds).
3. **Game lift** — `ppu_loader` → `ppu_lifter` → `post_lift` →
   `trainer_post_lift` → `optimize_pdi_leaf` / `optimize_pdi_leaves` produce
   `recompiled/`.
4. **PRX lift** (libsre) is skipped — the build works without it (SPURS tasks
   run in the interpreter). Provide `prx_src/` via `generatedGameData` if you
   want the lifted firmware module; otherwise empty libsre tables are linked.

The dump's `EMAIN.SELF` must carry a valid SCE header (`0x53434500`); the build
fails early with a clear message if it does not.

## Game data: pre-lifted (override)

Pass a directory that holds `recompiled/` (and optionally `prx_src/`):

```sh
nix build --impure --expr '
  let f = builtins.getFlake (toString ./.);
  in (f.legacyPackages.x86_64-linux.project-grand-tourer-advanced.override {
    generatedGameData = /path/to/lift;
  })'
```

## Running

The default `gameFiles` is `gt6bces01893`, so every lift step runs during
`nix build`: locate and decrypt `EMAIN.SELF`, lift the PPU code, apply the
RPCS3 patches and the post-lift passes. Nothing is lifted at run time.

The build targets **x86-64-v3** (AVX2, FMA, BMI1/2, LZCNT, MOVBE, POPCNT,
F16C) for the port's sources, the runtime and the lifted PPU and SPU code. The
instruction set is set by the recipe, not read from the build machine, so the
result is the same on any x86-64 build host. It needs an x86-64-v3 CPU to run.

`nix run` (and the `GT6Recomp` wrapper) decrypts `EMAIN.ELF` into the store,
links the disc dump as `game/dev_bdvd`, and seeds a writable data dir under
`$XDG_DATA_HOME/project-grand-tourer-advanced` (`hdd0` / `hdd1` / `dev_flash`,
with `hdd0/game/BCES01893` → the dump's `PS3_GAME` on first launch):

```sh
nix run <flake>#project-grand-tourer-advanced
```

Or name another ELF directly (its folder is then the game folder):

```sh
nix run <flake>#project-grand-tourer-advanced -- /path/to/game/EMAIN.ELF
```

The `PS3_VFS_ROOT`, `PS3_HDD0_ROOT`, `PS3_HDD1_ROOT` and `PS3_DEV_FLASH`
variables override each folder. Full official updates beyond the 1.22
`EMAIN.SELF` overlay are not extracted into `hdd0` yet; add them under the
XDG `hdd0` tree if the game asks for update data.

## Updates

```sh
out=$(nix build .#legacyPackages.$(nix eval --raw --impure --expr 'builtins.currentSystem').project-grand-tourer-advanced.updateScript --no-link --print-out-paths)
"$out"/bin/update-project-grand-tourer-advanced
```

Rebase `linux-port.patch` / `main-posix-paths.patch` if the new tag moves the
touched hunks, then `nix build .#project-grand-tourer-advanced`.

## What is verified

The Linux host sources compile with clang against the release's pinned
ps3recomp submodule plus `patches/*.patch`. The lift pipeline runs from
`gt6bces01893` (1.22 SELF). `nix run` loads `EMAIN.ELF`, mounts the disc VFS,
and reaches `cellGame` / GCM / SPU init. Full runtime (Vulkan output, input,
audio) is unverified.
