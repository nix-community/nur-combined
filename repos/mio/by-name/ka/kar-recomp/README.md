# kar-recomp

Static recompilation of *Kirby Air Riders* (Nintendo Switch 2, v1.3.3 / `v458752`) for x86-64 Linux, built during `nix build` using upstream's build scripts:

- builds the SM86 SASS encoding spec from CUDA 12.8 `nvdisasm`/`ptxas` (`sm86/spec/spec.py`)
- builds the native Rust PyO3 accelerators `ns2_sm86` and `ns2_recomp` (`rust/`)
- extracts and translates SM86 shaders offline to SPIR-V, builds `pipeline-pairs.bin`, and packs `spirv/shaders.pack` (`tools/shaders/{extract_title,pipeline_pairs,translate,pack}.py`)
- extracts ExeFS (`main`, `sdk`, and RomFS AOT module `effect_script`) and lifts all three AArch64 modules to C (`recomp/gen.py`)
- compiles and links the runtime (`kar`) and game code library (`kargame.so`) (`tools/build/build.py --dist`)
- generates the procedural vector UI font (`tools/fonts/build_kar_font.py`) and phase table (`tools/prepare/seqnodes.py`)
- runs `--selftest`, `--probe-cfg`, `--probe-gfx-abi`, and `--probe-fs`

By default, `gameDump` uses the packaged `kar` dump (`Kirby Air Riders [040077201BE50000][v458752].nup`). Override `gameDump` (a `.nup` file, `.nx` file, loose `exefs/` + `romfs/` directory, or a directory containing a `.nup`/`.nx` archive) or `cpu` (`"v3"` default, `"noavx2"` for x86-64-v2 CPUs) with `.override`.

Run `kar-recomp` (opens the start screen; pass `--play` or run `kar-recomp-play` to launch directly, or `--prewarm` to prewarm Vulkan shader pipelines). Immutable game assets and the `.nup` RomFS stay in the Nix store; saves (`profile/`), logs, `kar.ini`, and Vulkan pipeline caches live under XDG user directories (`XDG_DATA_HOME`, `XDG_CACHE_HOME`).
