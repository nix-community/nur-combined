# SP2 Recomp

`sp2recomp` consumes the torrent-backed `sp2` package by default and performs
the full Splatoon 2 v5.5.2 recompilation during `nix build`:

- decompresses the NSZ base and update packages with `nsz`
- applies the update delta and extracts ExeFS/RomFS with `nstool`
- runs upstream `generate.py` to lift both NSO modules to C++
- compiles the Wonder runtime natively against the generated game code
- verifies the executable and stages the runtime, shader compiler, and game data

The runtime comes from BelmanteGu's Wonder project, whose reference platform is
Apple Silicon macOS. The package builds it natively on both hosts:

- **Darwin**: a Mach-O executable against the preserved `platform_mac.cpp` host
  layer, with SDL3, MoltenVK and the native .NET shader translator.
- **Linux**: an ELF executable against `native/platform_linux.cpp`, a port of
  that host layer to Linux (SDL3 window, gamepad and audio, a Vulkan surface
  from SDL for X11/Wayland or `VK_EXT_headless_surface` without a display, and
  POSIX fault handling). No Wine and no Windows PE are involved; the renderer is
  the runtime's own Vulkan backend against the system Vulkan loader.

Both packages ship the complete 27,530-shader cache; first launch seeds it
atomically into the user state directory. `sp2recomp --compile-shaders-only`
verifies or fills that cache without starting the game.

User saves and caches live under `$XDG_DATA_HOME/sp2recomp` (or
`SP2_RECOMP_STATE_DIR`). Linux runs need a Vulkan 1.3 driver; the wrapper puts
SDL3 and the Vulkan loader on the library path.

Override `gameDump`, `baseGame`, `updateGame`, or `keys` to build from another
matching dump.
