# GT4Recomp host build

This package builds the host-side portion of
`escarneiro/gt4-staticrecomp` branch `task/074-linux-host-build`. It includes
the upstream CTest fixtures for pacing, display handling, memory cards,
controls, input, CoreGS-adjacent code, and the SDL3 host paths.

The local patch adds macOS support to the upstream host CMake gate and clock
code. On macOS the frame pacer uses `mach_absolute_time` / `mach_wait_until`,
while Linux keeps `CLOCK_MONOTONIC` and `clock_nanosleep`.

This is a validation package, not the playable game. The Linux-only playable
`gt4recomp` path remains separately packaged until the upstream branch's
complete game runtime is integrated reproducibly in Nix.

On Darwin, `gt4recomp` resolves to this host-validation package because the
upstream branch does not yet have a macOS game host. These commands all build
the same Darwin test gate:

```sh
nix build .#gt4recomp
nix build .#gt4recomp-host
nix build .#gt4recomp.hostTests
```
