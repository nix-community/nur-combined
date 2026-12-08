# SP2 Recomp

Two packages share one recompilation:

- **`sp2recomp`** performs the whole recompilation during `nix build`. It
  consumes the torrent-backed `sp2` package by default and:

  - decompresses the NSZ base and update packages with `nsz`
  - applies the update delta and extracts ExeFS/RomFS with `nstool`
  - runs upstream `generate.py` to lift both NSO modules to C++
  - compiles the Wonder runtime natively against the generated game code
  - prebuilds the 27,530-shader cache with the upstream shader compiler

  Its output is the recompiled runtime (`bin/sp2recomp`) plus the generated
  analysis, `modules.json` and the prebuilt shader cache; `passthru.compiled`,
  `passthru.nativeShaderCache`, `passthru.gameData` and `passthru.generated`
  expose the same pieces to other expressions.

- **`sp2recomp-launcher`** turns that output into the playable application: the
  runtime, the game data, the shader cache, the upstream shader tools and
  licenses, and a wrapper at `bin/sp2recomp` that seeds writable user state on
  first launch. `nix run .#sp2recomp-launcher` starts the game.

The runtime comes from BelmanteGu's Wonder project, whose reference platform is
Apple Silicon macOS. The package builds it natively on both hosts:

- **Darwin**: a Mach-O executable against the preserved `platform_mac.cpp` host
  layer, with SDL3, MoltenVK and the native .NET shader translator.
- **Linux**: an ELF executable against `native/platform_linux.cpp`, a port of
  that host layer to Linux (SDL3 window, gamepad and audio, a Vulkan surface
  from SDL for X11/Wayland or `VK_EXT_headless_surface` without a display, and
  POSIX fault handling). No Wine and no Windows PE are involved; the renderer is
  the runtime's own Vulkan backend against the system Vulkan loader.

The launcher ships the complete shader cache; first launch seeds it atomically
into the user state directory. `sp2recomp --compile-shaders-only` verifies or
fills that cache without starting the game.

User saves and caches live under `$XDG_DATA_HOME/sp2recomp` (or
`SP2_RECOMP_STATE_DIR`). Linux runs need a Vulkan 1.3 driver; the wrapper puts
SDL3 and the Vulkan loader on the library path.

Override `gameDump`, `baseGame`, `updateGame`, or `keys` on `sp2recomp` to build
from another matching dump, and pass that derivation to the launcher:

```nix
sp2recomp-launcher.override {
  sp2recomp = sp2recomp.override { gameDump = /path/to/another/dump; };
}
```
