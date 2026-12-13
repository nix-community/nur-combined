# SP2 Recomp

Three packages share one pipeline:

- **`sp2recomp-launcher`** is the game-free host launcher: it bundles only the
  portable managed `.NET` shader-translator assemblies, upstream licenses, the
  shared UI font, and the wrapper script (`bin/sp2recomp-launcher`) that seeds
  writable user state and configures SDL3, Vulkan, `.NET`, and `spirv-val`. It
  contains no game dump, extracted assets, or recompiled game code.

- **`sp2recomp`** is the complete playable game. It consumes the torrent-backed
  `sp2` package by default and performs the whole recompilation during
  `nix build`:

  - decompresses the NSZ base and update packages with `nsz`
  - applies the update delta and extracts ExeFS/RomFS with `nstool`
  - runs upstream `generate.py` to lift both NSO modules to C++
  - compiles the Wonder runtime natively against the generated game code
  - prebuilds the 27,530-shader cache with the upstream shader compiler

  It bundles the native runtime, extracted game assets (`extract`, `analysis`),
  `modules.json`, and the prebuilt shader cache, and exposes `bin/sp2recomp`
  via `sp2recomp-launcher`. `nix run .#sp2recomp` starts the game.
  `passthru.compiled`, `passthru.nativeShaderCache`, `passthru.gameData`,
  `passthru.generated`, `passthru.pythonEnv`, and `passthru.launcher` expose
  the pieces to other expressions.

- **`sp2recomp-windows`** is the Windows x64 target of the same recompilation:
  it cross-compiles the runtime with llvm-mingw against the generated code that
  `sp2recomp` exposes through `passthru`, so nothing from the pipeline runs
  twice. All Windows-specific pins (the llvm-mingw release and its hashes) live
  in that package; building it requires an x86_64 Linux or Darwin builder.

The runtime comes from BelmanteGu's Wonder project, whose reference platform is
Apple Silicon macOS. The package builds it natively on both hosts:

- **Darwin**: a Mach-O executable against the preserved `platform_mac.cpp` host
  layer, with SDL3, MoltenVK and the native .NET shader translator. On supported
  Apple Silicon MacBooks, set `SP2_RECOMP_MACBOOK_GYRO=1` to use the built-in
  accelerometer and gyroscope for Splatoon's six-axis aim input. The sensor is
  opt in; desktop Macs and MacBooks without the IMU continue without sensor input.
- **Linux**: an ELF executable against `native/platform_linux.cpp`, a port of
  that host layer to Linux (SDL3 window, gamepad and audio, a Vulkan surface
  from SDL for X11/Wayland or `VK_EXT_headless_surface` without a display, and
  POSIX fault handling). No Wine and no Windows PE are involved; the renderer is
  the runtime's own Vulkan backend against the system Vulkan loader.

`sp2recomp` ships the complete shader cache; first launch seeds it atomically
into the user state directory. `sp2recomp --compile-shaders-only` verifies or
fills that cache without starting the game.

Only device-neutral parts of the release are bundled, so the package contents
are portable between machines of the same platform:

- the shader cache is driver-neutral SPIR-V keyed by the guest shader hash
  (SPIR-V 1.3, built with no Vulkan device present), so any GPU/driver either
  finds it valid or recompiles on its own;
- per-device Vulkan pipeline caches (`pipelines_<vendor>_<device>.bin`) are
  never bundled — the runtime writes them into the user state cache and
  discards one whose `pipelineCacheUUID` does not match the running GPU;
- from the upstream Windows release only the managed shader-translator
  assemblies are installed in `sp2recomp-launcher`. Its private win-x64 .NET
  runtime, PE host binaries, `spirv-val.exe` and `bundled-runtime.json` are
  dropped, because the native runtime uses the nixpkgs .NET SDK and
  `spirv-tools` here.

User saves and caches live under `$XDG_DATA_HOME/sp2recomp` (or
`SP2_RECOMP_STATE_DIR`). Linux runs need a Vulkan 1.3 driver; the launcher puts
SDL3 and the Vulkan loader on the library path.

MacBook motion input can be enabled for one run with
`SP2_RECOMP_MACBOOK_GYRO=1 sp2recomp`. The sensor stream uses Apple's built-in
motion hardware through IOKit and does not require running the game as root.

Override `gameDump`, `baseGame`, `updateGame`, or `keys` on `sp2recomp` to build
from another matching dump:

```nix
sp2recomp.override { gameDump = /path/to/another/dump; }
```
