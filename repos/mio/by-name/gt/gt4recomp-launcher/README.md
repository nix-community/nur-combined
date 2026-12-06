# GT4Recomp launcher host build

`nix build .#gt4recomp-launcher` builds the host-side libraries and runs
the upstream CTest suite from the `task/074-linux-host-build` branch of
`escarneiro/gt4-staticrecomp`. The fixtures exercise pacing, display handling,
memory cards, controls, input, and the SDL3 host paths.

On macOS, the local patch enables the host build and uses Mach absolute time
for frame pacing. Linux uses `CLOCK_MONOTONIC` and `clock_nanosleep`.

On x86-64 Linux, `nix build .#gt4recomp` builds the playable game and
`nix build .#gt4recomp.hostTests` builds this host suite.
