# Ring Fit Recomp

Static recompilation of *Ring Fit Adventure* 1.2.0 for x86-64 Linux, built during `nix build` using upstream's build scripts:

- builds patched `hactool` (`tools/build_hactool.py`)
- extracts and verifies the 1.2.0 ExeFS and merged RomFS (`tools/extract.py`)
- builds and smoke-tests the Ryujinx Maxwell-to-SPIR-V shader translator (`ringfit_xlate`)
- lifts the 1.2.0 Switch modules to C (`recomp/gen.py`)
- compiles and links the native Linux binary (`tools/build_game.py`) and runs `ringfit --selftest`

By default, `gameDump` uses the packaged `ring-fit` dump (1.0.0 base NSP and 1.2.0 `v327680` update NSP) and `keys` fetches `AfterHrs/prodkeys`. Override `gameDump` (or `ring-fit`, `baseNsp` / `updateNsp`), `keys`, or `cpu` (`"v3"` default, `"v2"` for SSE4.2-only CPUs) with `.override`.

Run `ring-fit-recomp` (or `ring-fit-recomp-play`). Immutable game assets live in the Nix store; saves (`profile/`), shader/pipeline caches, and `ringfit.ini` are stored under XDG user directories (`XDG_DATA_HOME`, `XDG_CACHE_HOME`, `XDG_CONFIG_HOME`).
