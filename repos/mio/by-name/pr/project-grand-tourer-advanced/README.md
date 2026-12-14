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

## Game data needed

The port runs lifted game code. That lift comes from your own disc and cannot
be shipped. Build the lift with `BUILD.md` steps 3 and 3b from the upstream
repository, then pass the directory that holds `recompiled/` and `prx_src/`:

```sh
nix build --impure --expr '
  let f = builtins.getFlake (toString ./.);
  in (f.packages.x86_64-linux.project-grand-tourer-advanced.override {
    generatedGameData = /path/to/lift;
  })'
```

Without `generatedGameData` the build stops with a message that says so.

## What is verified

The Linux host sources compile with clang against ps3recomp v0.18.0 plus the
release's `patches/*.patch`. The final link needs the lifted game code, so a
complete build was **not** run here: no disc data is available on the build
host. Runtime (Vulkan output, input, audio) is unverified.
