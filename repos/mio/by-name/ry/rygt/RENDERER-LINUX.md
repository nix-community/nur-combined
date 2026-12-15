# Renderer on Linux: state of the port

The GT7 renderer (`renderer/`, shadGT) is a shadPS4 fork whose build refused to run anywhere but
Windows (`renderer/CMakeLists.txt`: `shadGT supports Windows builds only`). This note records what
the Linux port changes, how to build it, and what is still missing.

The port now **builds and links**: `nix build .#rygt` produces
`lib/rygt/libSceVideoOut.prx` (a Linux shared object), and the library loads with all symbols
resolved (`dlopen` with immediate binding). The ported GT7 1.71 starts: it prints its launch,
memory and app0 lines, then crashes in the guest libc start-up code (see "What is not verified").

## Changes (`patches/renderer-linux.patch`)

- The Windows-only build gate in `renderer/CMakeLists.txt` is removed, and
  `renderer/externals/CMakeLists.txt` uses the host's FFmpeg through `pkg-config` on non-Windows
  hosts (the prebuilt archives are Windows/macOS only).
- `<intrin.h>` (MSVC) becomes `<x86intrin.h>` on other compilers, in the 13 files that include it.
  `-fdeclspec -fms-extensions` are passed instead of MSVC's keywords, and `magic_enum`'s range is
  widened for enums with named values past the default 128.
- `ryty_gpu/compat/`: a small Windows header set (`windows.h`, `io.h`, `share.h`, `tlhelp32.h`,
  `bcrypt.h`) so the Windows-shaped sources compile unchanged on Linux. It has the types and the
  calls the code uses: file handles, events, thread IDs, PE headers and sections, module handles,
  and the bcrypt entry points.
- `ryty_gpu/native/`, `src/video_core/renderer_vulkan/vk_rasterizer_native.cpp` and
  `ryty_gpu/native/shadow.cpp` build on Linux: the native renderer and the shadow checks are part
  of the library.
- `ryty_gpu/ryty_linux_kernel.cpp`: the library's own copy of the kernel's errno and signal
  number conversions. A Linux shared object cannot import them from the executable, so the two
  small conversion tables are repeated here.
- `ryty_gpu/gen_exports.py` names each NID export as an ELF symbol (quoted assembler label), as
  `core/libs/placeholders/generate.py` does, instead of the Windows `.def` file.
- `src/common/path_util.cpp`: an unset or read-only `HOME` no longer stops the renderer, and a
  configuration folder that cannot be made is ignored.
- `RYTY_HEADLESS=1` skips the window thread, the Vulkan presenter and the VideoOut present thread,
  so the library initializes on a host without a display (the build checks set it). Without it,
  a missing SDL video device makes the window thread fail, and the failure now ends the process
  with a nonzero status instead of hanging: `src/common/assert.cpp` no longer runs
  `Emulator::Shutdown()` from that thread, which deadlocks in the exit handlers.

### The parts that stay Windows-only

`ryty_gpu/RytyGpu.cmake` lists them in `RYTY_WINDOWS_ONLY_SOURCES`; they are left out of the
non-Windows library, and `ryty_gpu/ryty_linux_stubs.cpp` gives their callers the same entry points,
reporting "off":

| Module | Why |
| --- | --- |
| `ryty_dlssg.cpp`, `ryty_xess.cpp`, `ryty_framegen.cpp` | they load the vendors' Windows DLLs (Streamline, `libxess.dll`, `amd_fidelityfx_framegen_vk.dll`) |
| `gts_photo_export.cpp`, `gts_file_share.cpp`, `gts_replay_video.cpp` | photo and video export go through the Windows media stack |
| `ryty_write_watch.cpp`, `ryty_fault_xstate.cpp`, `ryty_red_zone.cpp` | hardware write watchpoints, the AVX state hook the Windows exception dispatcher calls, and PE red-zone rewriting |
| `ryty_game_patch.cpp`, `ryty_camera_runtime.cpp` | the game's code patches, the race and camera hooks, and the PS4 camera runtime, which validate and rewrite the game's PE image |

With the stubs the wide-scene, race, photo-mode and camera answers are all "no", the upscalers and
frame generation stay off, and the game keeps its own patches and settings. The GNM commands to
Vulkan path, the shader translation and presentation do not go through any of them.

## Building it

`renderer.nix` builds the library: `clangStdenv`, `cmake`, `ninja`, `pkg-config`, `python3`, and
the system libraries (SDL3, Vulkan headers and loader, VMA, FFmpeg, boost, fmt, glslang, and the
X11/audio set), with `-DENABLE_SYSTEM_LIBRARIES=ON -DSHADGT_RYTY_GPU=ON`. It builds the
`ryty_gpu` and `ryty_audio3d` targets.

```sh
git add by-name/ry/rygt   # the flake ignores untracked files
nix build .#rygt
```

`rygt` installs the library as `$out/lib/rygt/libSceVideoOut.prx`, over the placeholder that
`core/libs` builds. The two must not be installed side by side. The build's own check loads the
library and requires the GNM driver NIDs to be exported under their own names; the runtime checks
in `test-linux-runtime.py` and `gt7/test-gt7-stubs.py` load it too. The runtime check also
opens an Audio3d port through `libSceAudio3d.prx` and verifies its forwarding to the native
`libSceAudioOut.prx`.

## What is not verified

- GT7 boot, shader compilation, presentation and in-game renderer behavior remain unverified.
- The loader no longer stops at NID `TjAutbrkr60` (`sceNpWebApi2SetRequestTimeout`):
  `libSceNpWebApi2.prx` now exports it and the two push-event calls GT7 imports.
  Linux game-serial detection and `SHADGT_GAME=gt7` now keep `/app0` on
  `app0/CUSA24769`. The port still aborts soon after that
  (`terminate called without an active exception`).
