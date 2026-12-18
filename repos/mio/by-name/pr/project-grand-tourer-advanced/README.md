# project-grand-tourer-advanced

The Linux and macOS build of [PrimeTimerer/Project-Grand-Tourer-Advanced][upstream], a
native PC port of Gran Turismo 6 (PS3, EU disc BCES01893, update 1.22). The
upstream project is Windows/Direct3D 12 only; `linux-port.patch` adds a Linux
build on ps3recomp's Vulkan RSX backend, and `darwin-port.patch` adds the macOS
build on ps3recomp's Metal RSX backend.

[upstream]: https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced

## What the patch changes

- `CMakeLists.txt` builds the Vulkan RSX backend (`-DPS3RECOMP_RSX_VULKAN=ON`)
  and leaves out the Direct3D 12-only sources: the Dear ImGui D3D12 backend and
  the `/ENTRY` CPU check.
- `<windows.h>` resolves to ps3recomp's POSIX Win32 shim, and
  `gt6_posix_compat.h` supplies the few names the shim does not have.
- The runner's D3D12 backend calls are mapped to the Vulkan backend on Linux
  and the Metal backend on macOS (`darwin-port.patch`).
- Windows-only diagnostics (PE image and TEB walks, the foreground-window F12
  capture gate, waitable-timer pacing) are compiled out or answer "not
  available".
- On arm64 the x86 SIMD flags are left out: `CMakeLists.txt` uses the portable
  SPU paths, the native audio sources guard `<immintrin.h>`, and
  `ps3recomp-arm64-spu-globals.patch` moves the shared SPU gate globals out of
  the AVX2 branch so arm64 job modules link against them. `gt6_host.cpp` and
  `gt6_watch_write.h` use the POSIX/arm64 `CONTEXT` fields, and
  `gt6_posix_compat.h` implements `GetModuleFileNameA` with
  `_NSGetExecutablePath` on macOS.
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
- `stubs-param-sfo-vfs.patch` reads `PARAM.SFO` from `PS3_VFS_ROOT/PS3_GAME`
  when present so HDD0 can be saves-only.

## Game data: full pipeline from disc dump (default)

By default the build takes `gt6bces01893` (EU disc dump with official update
1.22 overlaid onto `EMAIN.SELF`) and runs the lift pipeline during the Nix
build:

1. **Locate `EMAIN.SELF`** — from the dump directory, or (if `gameFiles` is an
   ISO) extract it with `7z`.
2. **SELF → ELF** — on Linux, RPCS3's CLI (`rpcs3 --decrypt`) decrypts the
   APP-type SELF to `EMAIN.ELF`. RPCS3 carries the SELF decryption keys, so no
   firmware is needed for this step (it prints "Missing Firmware" but succeeds).
   RPCS3 is Linux-only in nixpkgs, so on macOS the build uses GT5's
   `ps3_unlock.py` with the same pinned RPCS3 key vault and Nix's libcrypto,
   passing the GT6 klicensee (`9FF234B190B48AFE5AD0D89BBC864724`).
3. **Game lift** — `ppu_loader` → `ppu_lifter` → `post_lift` →
   `trainer_post_lift` → `optimize_pdi_leaf` / `optimize_pdi_leaves` produce
   `recompiled/`.
4. **Firmware lift** — Linux extracts `libsre.prx` from the pinned Sony PS3
   firmware 4.93 using RPCS3. The build lifts the firmware's PPU code, scans
   its SPU images, and supplies the relocated image from the Nix store. On
   macOS, pass a decrypted 4.93 `libsre.prx` as the `firmwarePrx` package
   override to enable this path. Without it, macOS uses HLE for SPURS, which
   can drop the game's JobChain workloads during startup.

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

On x86-64 the build targets **x86-64-v3** (AVX2, FMA, BMI1/2, LZCNT, MOVBE,
POPCNT, F16C) for the port's sources, the runtime and the lifted PPU and SPU
code. The instruction set is set by the recipe, not read from the build machine,
so the result is the same on any x86-64 build host. It needs an x86-64-v3 CPU to
run. On aarch64 (including `aarch64-darwin`) the portable NEON/scalar paths are
used instead.

`nix run` (and the `GT6Recomp` wrapper) ships decrypted `EMAIN.ELF` in the store
and points env roots at store paths — no HOME copies or symlinks of game data:

- `PS3_VFS_ROOT` → disc dump (`gt6bces01893`, `GT.VOL` already merged)
- `PS3_USRDIR_OVERLAY` → store-built 1.22 `PDIPFS` on Linux
- `PS3_HDD0_ROOT` → `$XDG_DATA_HOME/project-grand-tourer-advanced/hdd0` (saves only)

`PARAM.SFO` is read from the dump via `stubs-param-sfo-vfs.patch`.

```sh
nix run <flake>#project-grand-tourer-advanced
```

If an older launch left a copied/symlink title under hdd0, you can remove it
(optional; saves under `hdd0/home/` are unrelated):

```sh
rm -rf ~/.local/share/project-grand-tourer-advanced/hdd0/game/BCES01893
```

Or name another ELF directly (its folder is then the game folder):

```sh
nix run <flake>#project-grand-tourer-advanced -- /path/to/game/EMAIN.ELF
```

`PS3_VFS_ROOT`, `PS3_HDD0_ROOT`, `PS3_HDD1_ROOT`, `PS3_DEV_FLASH`, and
`PS3_USRDIR_OVERLAY` override each root. Pass a previously merged `USRDIR`
as the `mergedUsrdir` build override to package its `PDIPFS`. The default
build still uses the unmerged 1.22 seed. The experimental Linux
`buildMergedUsrdir` override stages updates 01.01 through 01.22 and runs the
original installer in RPCS3. The standalone installer wrote patched assets,
but the build sandbox crashed in RPCS3 before the merge could complete.
SPU job modules are lifted from
`EMAIN.ELF` during the build (`lift_jobmods.py --engine-zero-base`). Optional
RPCS3-cache `spu_jobs/entry_hints.json` (via `tools/spu_cache_hints.py`) improves
coverage of indirect-only entries; without it those entries stay interpreted.
The job-manager policy module is fingerprint-registered for the HLE SPURS kernel
(without that, every workload logs `PM NOT LIFTED` and never runs). SGX audio
jobs lift from `EMAIN.ELF`. The audio JobChain policy lifts from `libsre.prx`
when the firmware input is available.

## Updates

```sh
out=$(nix build .#legacyPackages.$(nix eval --raw --impure --expr 'builtins.currentSystem').project-grand-tourer-advanced.updateScript --no-link --print-out-paths)
"$out"/bin/update-project-grand-tourer-advanced
```

Rebase `linux-port.patch` / `darwin-port.patch` / `main-posix-paths.patch` /
`stubs-param-sfo-vfs.patch` if the new tag moves the touched hunks, then
`nix build .#project-grand-tourer-advanced`.

## Linux window regression test

Run `./by-name/pr/project-grand-tourer-advanced/test-vulkan-window.sh ./result/bin/GT6Recomp`
from an x86-64 Linux Wayland session with glibc, Vulkan, a C compiler, and
Vulkan headers available.
The test makes the first format enumeration report more than 64 formats and
return `VK_INCOMPLETE`. It checks that the game retries and creates a swapchain.
The original package opened the window but dropped 16 SPURS JobChain images
during startup. With the 4.93 firmware lift, Linux loads 440 libsre functions
and no longer reports those dispatch misses in the startup smoke test. The window stayed black across 16 captures taken three seconds apart under
Xvfb before the real sys_lwcond wait was enabled on Linux (the upstream
implementation was guarded by _WIN32, so Linux fell back to a poll-style
wait that let the game reuse a stack-allocated event object). That guard
is now removed; visual verification on the Framework 13 Intel Arc B390 is
still pending.

## What is verified

The packaged EMAIN.ELF and GT.VOL match upstream's expected SHA-256 values.
The firmware-only startup test reached the Vulkan swapchain and guest flips
with the incomplete 1.22 seed. The merged-data build and the Framework 13's
Intel Arc B390 still need rendering verification.
