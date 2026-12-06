# SP2 Recomp

`sp2recomp` consumes the torrent-backed `sp2` package by default and performs
the full Splatoon 2 v5.5.2 recompilation during `nix build`:

- decompresses the NSZ base and update packages with `nsz`
- applies the update delta and extracts ExeFS/RomFS with `nstool`
- runs upstream `generate.py` to lift both NSO modules to C++
- cross-compiles and links the Windows x64 executable with LLVM-MinGW
- verifies the PE output and stages the runtime, shader compiler, and game data

The runtime comes from BelmanteGu's Wonder project, whose reference platform is
Apple Silicon macOS. On Darwin, `sp2recomp` builds the native Mach-O executable
against the preserved `platform_mac.cpp` host layer and uses SDL3, MoltenVK and
the native .NET translator. The Darwin package also builds and ships the
complete 27,530-shader cache; first launch seeds it atomically into the user
state directory. `sp2recomp --compile-shaders-only` verifies or fills that
cache without starting the game.

Linux keeps upstream's Windows executable and launches it through Wine; set
`SP2_RECOMP_WINE`, or override `wineExe`, when Wine is not already on `PATH`.
User saves and caches live under `$XDG_DATA_HOME/sp2recomp` (or
`SP2_RECOMP_STATE_DIR`).

Override `gameDump`, `baseGame`, `updateGame`, or `keys` to build from another
matching dump.
