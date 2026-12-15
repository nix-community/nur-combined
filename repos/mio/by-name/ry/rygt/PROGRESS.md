# RyGT progress

## 2026-12-15

### Completed

- GT7 no longer stops at the loader with `undefined symbol: TjAutbrkr60`.
  `linux-npwebapi2.patch` adds `sceNpWebApi2SetRequestTimeout`,
  `sceNpWebApi2PushEventAbortHandle` and
  `sceNpWebApi2PushEventSetHandleTimeout` to the runtime's
  `libSceNpWebApi2.prx`. `nid_patcher` exports them as the NIDs GT7 imports
  (`TjAutbrkr60`, `1OLgvahaSco`, `KWkc6Q3tjXc`). The package's install check
  now requires those three exports.
- Linux `GameSerial::Detect()` always reported GT Sport (`CUSA03220`) unless
  `SHADGT_GAME=gt7` was set, so a ported `GT7` mapped `/app0` to the bare
  `app0` folder and then crashed in guest `sceLibcBacktraceSelf`. Detection
  now reads `/proc/self/exe` (including the `GT7` stem without `.exe`), and
  `rygt7`'s wrapper exports `SHADGT_GAME=gt7`. Its postInstall smoke reads
  `logs/CUSA24769/stderr.log` and requires the `app0/CUSA24769` line.

### Remaining

- With the correct serial, GT7 still aborts soon after startup
  (`terminate called without an active exception`). No GPU or display is
  available on this host, so rendering stays unverified.

## 2026-12-13

### Renderer on Linux (builds, loads)

- The renderer now builds on Linux: `renderer.nix` (called from `rygt`) makes
  `lib/rygt/libSceVideoOut.prx` with `clangStdenv`, and `rygt` installs it over
  the `core/libs` placeholder. `nix build .#rygt` passes, including its check
  that the library loads and exports the GNM driver NIDs.
- Changes in `patches/renderer-linux.patch`: the Windows build gate is gone,
  FFmpeg comes from the host, `<intrin.h>` is portable, `magic_enum`'s range is
  widened, `ryty_gpu/compat/` supplies the Windows headers the sources use, the
  native renderer and shadow checks compile, NID exports are ELF symbol names,
  and an unset or read-only `HOME` no longer stops the renderer. `RYTY_HEADLESS=1`
  skips the window, the Vulkan presenter and the present thread, so the library
  also initializes on a host without a display (the runtime check uses it); a
  failed window now ends the process instead of hanging.
- The modules that need Windows DLLs or the game's PE image are left out and
  stubbed (`ryty_gpu/ryty_linux_stubs.cpp`): the upscalers and frame generation,
  photo and video export, the write-watch and fault layer, the game patches and
  the camera runtime. They report "off". `RENDERER-LINUX.md` has the list.
- Not verified: no GPU and no game data on this host, so boot, shaders, frames
  and every patched game behaviour are untested.

### Completed

- `rygt7` no longer stops with `symbol lookup error: undefined symbol: <NID>`.
  Its build reads the NIDs the ported `GT7` imports, keeps out the ones a
  library in the image's `DT_NEEDED` list exports, writes a no-op stub for each
  remaining NID, and preloads that stub library from the `GT7` wrapper. Each
  stub prints `[stub] <NID>` on its first call.
- Added a test on a fixture: it reproduces the loader failure without the stubs
  and checks that both NIDs resolve and call through with them.

### Remaining

- The stubs return 0, so the loader no longer stops the ported `GT7` at its
  first missing NID. How far the game gets, and whether the installed renderer
  draws anything, is unverified: this host has no game data and no GPU.

## 2026-12-10

### Completed

- The `placeholders` libraries are built on Linux too, so a ported GT7 finds
  every `libs/*.prx` its `DT_NEEDED` entries name. NID exports use quoted
  assembler labels (the same trick as the GT7 supplemental stub).
- Game modules in `sce_module` are SELF containers; the relinker now unwraps
  them and converts them to guest modules, so `libSceFios2`, `libSceSecure`
  and `logiWheel` no longer need native stand-ins.
- SELF unwrapping rewrites `PT_SCE_RELRO` to a writable `PT_LOAD`, as the
  manual Windows setup does. Without it 46k relocations targeted unmapped
  memory and glibc crashed while relocating the image.

### Remaining

- GT7 1.71 imports 272 NIDs the Linux runtime does not export. Most are
  shadGT's `libSceGnmDriver` renderer, plus `libSceVideoOut`,
  `libSceAudio3d` and `libSceNpWebApi2` calls. `rygt7` stubs them at build time
  (see 2026-12-13), so the game starts instead of stopping at the first one. The
  renderer is now ported (see 2026-12-13); audio and network calls still stub.

## 2026-12-06

### Completed

- `nix build .#rygt` passes, including the package's `installCheck`.
- `ryty` now accepts an unencrypted (fake-signed) PS4 SELF directly and unwraps it
  to the embedded ELF. Encrypted or compressed SELF segments are rejected with a
  clear error.
- The SELF unwrapper reconstructs segment data from SELF entries and handles the
  trailing SCE_VERSION payload used by real GT7 images.
- Added end-to-end checks through the `ryty` CLI for:
  - plain ELF input;
  - unencrypted SELF input;
  - rejection of an encrypted SELF;
  - preservation of a synthetic SCE_VERSION tail;
  - GT7's `libSceTextToSpeech.prx` NID forwarding, using the installed library.
- Fixed the GT7 POSIX stub assembly for current GNU `as`:
  - NID symbols containing `+` are quoted;
  - forwarders use GOT-relative loads before indirect jumps.

### Real GT7 validation

The local `gt7-ps4` store data contains CUSA24769 1.71. The extracted game SELF is
105,368,025 bytes and unwraps to a 105,193,289-byte ELF, matching the expected
embedded image size. A dry run with:

```sh
ryty --target linux --ps4 --skip-syscall-check --skip-sce-module --dry-run eboot.bin ./GT7
```

completes and reports 47,164 NID references.

### Remaining

- `--to-intel` still fails in the strict AMD-only instruction scan at file offset
  `0x3f11348` on an undecodable bare `0F 78` byte sequence. Real GT7's executable
  segment contains embedded data that the strict scanner cannot walk through.
- Without `--to-intel`, the strict syscall scan fails at `0x3f0d348` unless
  `--skip-syscall-check` is passed.
- GT7 boot and rendering are still unverified; the GT-specific shader path remains
  Windows-only.
- The x86-64 Darwin stub assembly has not been exercised on this Linux host.
