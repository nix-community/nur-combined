# GT4Recomp launcher host build

`nix build .#gt4recomp-launcher` builds the host-side libraries and runs
the upstream CTest suite from the `main` branch of
`escarneiro/gt4-staticrecomp`. The fixtures exercise pacing, display handling,
memory cards, controls, input, the SDL3 host paths and the CoreGS 3.0 core.
A local patch moves the CoreGS 3 sampler fixture into the texture part, where
its `hw_gs_lod.hpp` dependency exists.

On macOS, the local patch enables the host build and uses Mach absolute time
for frame pacing. Linux uses `CLOCK_MONOTONIC` and `clock_nanosleep`.

On x86-64 Linux, `nix build .#gt4recomp` builds the playable game and
`nix build .#gt4recomp.hostTests` builds this host suite.
