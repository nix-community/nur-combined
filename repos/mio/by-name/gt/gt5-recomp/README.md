# gt5-recomp

This package builds the Linux Vulkan or macOS Metal version from the pinned
GT5 Recomp and `ps3recomp` sources. The build lifts the game code from the
game files, which are not stored in this repository.

By default it takes its game disc from the `gt5` package (a torrent of the
Europe BCES00569 disc). The disc's executable is still locked there
(`PS3_GAME/USRDIR/EBOOT.BIN`), so the build unlocks it with the port's own
`ps3_unlock.py` and RPCS3's pinned key sources, both fetched as fixed-output
derivations:

```sh
nix build .#gt5-recomp
```

To use your own copy instead, override `gameFiles` with either layout. A disc
root with a title-id directory:

```text
/path/to/gt5-disc/
└── BCES00569/PS3_GAME/
    ├── PARAM.SFO
    └── USRDIR/
        ├── EBOOT.BIN
        └── GT.VOL
```

or a directory with a decrypted `EBOOT.elf` next to `PS3_GAME/`:

```text
/path/to/gt5-files/
├── EBOOT.elf
└── PS3_GAME/
    ├── PARAM.SFO
    └── USRDIR/
        └── GT.VOL
```

In both cases the build takes the title's `PS3_GAME` and, when only the locked
`EBOOT.BIN` is present, unlocks it. Override the disc like this:

```sh
nix build --impure --expr '
  let
    flake = builtins.getFlake (toString ./.);
    pkgs = flake.legacyPackages.x86_64-linux;
  in
  pkgs.gt5-recomp.override { gameFiles = /path/to/gt5-files; }
'
```

The supported build targets are `x86_64-linux`, `x86_64-darwin` and
`aarch64-darwin` (Apple Silicon). On x86-64 the package requires an x86-64-v3
CPU and builds with upstream's AVX2 mode. The upstream recompiler emits portable
C, not x86-64 machine code, so the same lifted code builds for arm64: on arm64
the build uses the runtime's NEON/scalar SPU paths and leaves out the x86-only
bits (the AVX2 hand-written natives, the `cpuid` guard). Those natives fall back
to the lifted code on arm64, so it works but some hot functions may be slower
than on x86-64. Linux uses Vulkan; macOS uses the Metal backend. On Apple
Silicon the build is a native arm64 binary and runs without Rosetta.

The build turns on upstream's `GT5_LINUX_FULL` flags (`GT5_PPU_NATIVE` and
`GT5_LINUX_DETAIL`) so Windows-parity race/detail hooks work on Linux.

Upstream now builds `gt5_ticks` + `gt5_governor` for `GT5_AUTO_DETAIL` on
Linux/macOS, defaults the Vulkan knobs (`VK_IMAGE_POOL`, `VK_RB_ASYNC`,
`VK_PIPELINE_PREBUILD`, `VK_CONST_DIRECT`) on unless `=0`, and makes the Linux
Vulkan window resizable. This package carries these code patches:

- `metal-blend-constant.patch` — adds the blend constant factors
  (`0x8001`..`0x8004`) and `set_blend_color` to the Metal backend, matching
  Vulkan. Without it the macOS menu text does not draw.
- `metal-stencil-depth-color.patch` — copies the stencil byte into channel B
  of Metal's depth-as-colour output (GT5's text cover reads glyph coverage
  from B) and clamps depth instead of clipping, so glyph stencil geometry
  outside the clip range still reaches the stencil buffer. Without it the
  macOS dialog text is blank.
- `metal-present-region.patch` — implements `present_region` and `present_frame`
  in the Metal backend so the window shows only the display buffer's top-left
  region. GT5 renders 1280x720 into a 2048x1080 surface; without it the picture
  stays in the top-left corner of the window.
- `metal-color-region.patch` — implements `color_region` in the Metal backend so
  a draw that samples a larger colour target as a smaller texture reads the
  target's top-left corner. GT5 renders its race scene as a smaller texture over
  a larger target; without it the track and cars fill only the upper half of
  the screen. Adds `libs/video/tests/test_metal_color_region.m` to cover it.
- `metal-readback-async.patch` — implements `readback_async` in the Metal
  backend so the draw engine's small streaming readbacks (GT5's 16x8
  auto-exposure sample and its brightness chain) copy into a shared staging
  buffer in command order and land when the GPU is done, instead of stopping
  the walker with a full GPU wait on every read. Adds
  `libs/video/tests/test_metal_readback_async.m` to cover it.
- `metal-texture-room.patch` — reports the Metal device's working set left
  through `texture_room_mb`, so the draw engine's texture cache grows past 1024
  while room remains instead of evicting hundreds of textures during a race.
  Raises the draw engine's object table to hold the larger cache. Adds
  `libs/video/tests/test_metal_texture_room.m` to cover it.
- `readback-steady.patch` — keeps a steady large readback async when the same
  copy appears twice in one picture or when more than one present names a
  picture, instead of resetting its run and falling back to blocking waits. It
  also keeps the small streaming-read table and the steady-copy table large
  enough for a race. Extends `test_rsx_draw_engine.c` to cover it.
- `vk-split-layout-volume.patch` — makes Vulkan pipelines with volume
  (`Texture3D`) shader declarations use the split descriptor layout, and
  clears volume units from model-load pipelines on backends without 3D
  textures. Without it a pipeline can use the shared layout while the shader
  binds its textures one by one (binding 17 and up), which makes Mesa's Intel
  Vulkan driver divide by zero when building the pipeline. It also bumps the
  pipeline-list format so old cached records are discarded.
- `macos-keyboard.patch` — reads the macOS keyboard through CoreGraphics
  (`CGEventSourceKeyState`) and checks focus with `NSApp.isActive`, because the
  Metal backend never initialises or pumps SDL video. Without it the keyboard
  fallback never sees focus or keys on macOS. It also drops key events in the
  Metal backend's event pump after the Cmd+Q check, because AppKit beeps for a
  key event that no responder handles.

The launcher always applies race-oriented fast defaults (diag logging off,
`PS3_NO_MIRROR`, `PS3_RACE_CARS=6`, `PS3_NO_INTERIOR`, `GT5_AUTO_DETAIL`) and
the Vulkan knobs above. Each can be overridden via the environment.
