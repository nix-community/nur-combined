# GT4Recomp Linux packaging checkpoint

Status: research checkpoint only; no runnable Linux package has been added.

## Revisions checked

- `moesuito/gt4-staticrecomp` `main`: `b0008e8a93b05ff0556cb3347204699c225d85bc`.
- `moesuito/gt4-staticrecomp` `linux/main`: `d38c635afd75c22315471725b1d9446a4c9a6953`.
- The fork's build guide pins its `ps2-web-recomp` donor at `1b4808793a12c45125262fd2d5f50a9ec9f7c020`.

## Findings

The donor runtime has some Linux-compatible code, including Linux futex and file-offset paths. The fork itself does not
yet have a Linux game build. Its `linux/main` branch contains the port plan, not an implementation. The current root
CMake project requires Windows x86-64 and MSVC-compatible `clang-cl`; the EE producer repeats those platform checks.

The port plan identifies additional work in the native game layer: window and input events, audio, Vulkan surface and
loader, clocks, paths and environment access, process startup, diagnostics, and achievements. The GSdx process path is
Windows-only. These are runtime changes, not just build-system flags.

The public source also omits the private generated EE game library required by the documented build. The native CMake
configuration verifies that library against a pinned hash. The build guide says the existing producer does not yet
replace it with an automated clean-checkout build from a user disc image. A Nix derivation cannot produce the playable
game until upstream supplies or supports that source-generation path and the Linux runtime port is implemented.

## Next implementation stages

1. Establish the platform seam described by the Linux port plan while preserving Windows behavior.
2. Add Linux compiler/build support for the portable translator and headless runtime components.
3. Port the native host systems, beginning with SDL3 window/input/audio and Vulkan surface creation.
4. Build the launcher for Linux with XDG paths and correct process supervision.
5. Add a source-only Linux package after the runtime and game-code generation path build from a clean checkout.

This checkpoint does not claim that a launcher-only build is a playable GT4Recomp package.
