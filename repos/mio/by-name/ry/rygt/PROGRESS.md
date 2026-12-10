# RyGT progress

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
  `libSceAudio3d` and `libSceNpWebApi2` calls. Starting `GT7` now stops with
  `symbol lookup error: undefined symbol: <NID>`; a running game needs the
  Windows-only renderer ported.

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
