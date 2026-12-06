# GT4Recomp Linux packaging progress

Status: research and packaging plan only. The current `gt4recomp` expression still builds
`snuri00/ps2-web-recomp`; the switch to the Linux port branch described below is not implemented yet.

## Decision

Package `escarneiro/gt4-staticrecomp` from the `task/074-linux-host-build` branch, revision
`4d150dce2fd793c2e2983031ce72934ec467a956`, as the single `gt4recomp` package. Remove the separate
`gt4-staticrecomp` stable/latest packaging and its Wine wrapper.

## Findings

- `moesuito/gt4-staticrecomp` `main` is `b0008e8a93b05ff0556cb3347204699c225d85bc`; it is still a Windows x86-64 build.
- `moesuito/gt4-staticrecomp` `linux/main` (`d38c635afd75c22315471725b1d9446a4c9a6953`) contains the Linux plan, not the implementation.
- PR #267 (`escarneiro:task/074-linux-host-build`) contains the working Linux host port. It builds and tests on Linux
  with CoreGS 2.0, VU0/VU1 AOT, the release game patches, SDL3 input/audio and X11/Wayland presentation. It is not merged upstream.
- The fork's `CORE.GT4` extraction path works with the repository's `gt4` ISO. The ISO's whole-disc hash differs from
  `docs/inputs/usa-v2.00.json` (its `SYSTEM.CNF` says `VER = 1.01`), but the extracted `CORE.GT4` is byte-identical to
  the pin (`sha256-85d26aa8430154967b2633eede929286694ac39e99762527edcec365fd642ff9`). Use `ee_producer.py prepare` with
  a pinned `CORE.GT4`, not `prepare --iso`.

## Build inputs and steps

1. Fetch the fork revision above.
2. Provide the pinned donor `snuri00/ps2-web-recomp` at
   `1b4808793a12c45125262fd2d5f50a9ec9f7c020`. The donor pins were taken from a CRLF checkout, and upstream's
   `verify_donor` also expects a real git worktree with that `HEAD` and a clean status.
3. Provide Python with `pycdlib` (the branch's `scripts/requirements.txt`) and extract `CORE.GT4` from `gt4`.
4. Run `tools/ee_producer/build_linux.sh` to prepare the ELF, build `eerecomp`, generate the EE units and record the
   Linux candidate library.
5. Build `gt4_vu_recomp`, then run `scripts/linux/v200-inputs.sh` to derive and pin-check the VU1/VU0 AOT images and
   tables, runtime capsules, license guard, USB/memcard/SPU2/IPU capsules, aspect translation and release units.
6. Build the nine WGSL shaders with `tools/wgsl_spirv` (Rust, naga 30.0.0, `Cargo.lock`).
7. Configure the root CMake tree with:
   - `GT4_DONOR`, `GT4_LINUX_PRODUCER`
   - `GT4_LINUX_PORT_DIR` (`prepare_external_vulkan.py --gs-stream-hooks --linux-surfaces`)
   - `GT4_LINUX_SHADER_DIR`
   - `GT4_LINUX_RUNTIME_CAPSULE`, `GT4_LINUX_VU1_GENERATED_DIR`, `GT4_LINUX_VU0_GENERATED_DIR`
   - `GT4_LINUX_LICENSE_GUARD`, `GT4_LINUX_GAME_UNITS`
   - the memcard, SPU2, IPU and USB capsules as available
   - `GT4_LINUX_HW_GS=ON`
8. Build `gt4_linux_window` and install it with a launcher that supplies the default disc, memory card, CoreGS 2.0
   settings and user-writable data directory.

Expected native dependencies include Clang, CMake/Ninja, SDL3, Vulkan headers/loader, `glslang`, FreeType,
Fontconfig, Python/pycdlib, Rust/cargo and the branch's build tools.

## Open packaging work

- Make the donor source a reproducible Nix input that satisfies `verify_donor` (CRLF files plus git revision/status).
- Package the `wgsl_spirv` Cargo dependencies.
- Drive the producer and input scripts from Nix without relying on `private/` paths outside the build tree.
- Add the launcher/wrapper and run a headless startup smoke check.
- Full `nix build .#gt4recomp` against the fork branch has not been attempted yet.
