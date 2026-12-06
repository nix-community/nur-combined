# Skate 3 recomp closure progress

Status as of 2026-12-06: changes are staged for commit. `skate3recomp` has
been rebuilt; `skate3recomp-plus` verification was skipped on request, so it
still needs a full `nix build .#skate3recomp-plus`.

## Changes

- `skate3recomp`
  - Added `bundleGameData` (default `true`). Setting it to `false` keeps the
    disc image and TU3 out of the runtime closure and leaves first-run setup
    asking for retail files.
  - Made native PipeWire support opt-in with `enablePipewire` (default
    `false`). ALSA and PulseAudio remain enabled by default.
- `skate3recomp-plus`
  - Added `bundleGameData` (default `true`), which gates prepared-city
    generation and installation.
  - Moved the raw Skate 3 disc, TU3, Skate 2 disc and DLC archives behind
    `bundleSetupSources` (default `false`), avoiding a duplicate ~14 GB in the
    runtime closure. Prepared cities still supply playable data.
  - Replaced full `ffmpeg` with `ffmpeg-headless`.
  - Made native PipeWire support opt-in, matching `skate3recomp`.

## Verification

- `nix build .#skate3recomp`: passes.
- `skate3recomp` closure with bundled game data: about 6.4 GiB.
- `nix build .#skate3recomp-plus`: not run to completion; the build was
  stopped because verification was skipped on request.

## Follow-up

- Run `nix build .#skate3recomp-plus` before relying on that default.
- Measure the plus closure once the build is available.
