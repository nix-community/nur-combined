# SP2 Recomp

`sp2recomp` consumes the torrent-backed `sp2` package by default and performs
the full Splatoon 2 v5.5.2 recompilation during `nix build`:

- decompresses the NSZ base and update packages with `nsz`
- applies the update delta and extracts ExeFS/RomFS with `nstool`
- runs upstream `generate.py` to lift both NSO modules to C++
- cross-compiles and links the Windows x64 executable with LLVM-MinGW
- verifies the PE output and stages the runtime, shader compiler, and game data

The same build runs on x86-64 Linux and Apple Silicon macOS. Darwin uses the
upstream macOS universal LLVM-MinGW toolchain. The resulting game is still a
Windows executable, so the `sp2recomp` launcher uses Wine. Set
`SP2_RECOMP_WINE` to a Wine executable, or override `wineExe`, when Wine is not
already on `PATH`. User saves and caches live under
`$XDG_DATA_HOME/sp2recomp` (or `SP2_RECOMP_STATE_DIR`).

Override `gameDump`, `baseGame`, `updateGame`, or `keys` to build from another
matching dump.
