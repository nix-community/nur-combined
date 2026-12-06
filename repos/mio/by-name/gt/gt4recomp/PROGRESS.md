# GT4Recomp packaging

`nix build .#gt4recomp` builds the playable x86-64 Linux game from
`escarneiro/gt4-staticrecomp` on `task/074-linux-host-build`. Nix extracts
`CORE.GT4` from the disc, runs the fork's EE producer and VU recompilers,
generates the runtime capsules and shaders, and compiles the CoreGS 2.0 game.
The fork uses a hash-pinned `ps2-web-recomp` donor for runtime and translator
source. The build recreates the CRLF checkout used by the fork's file pins.

`nix run .#gt4recomp` starts the installed game with the packaged disc by
default. It reads the upstream `game.ini` and keeps the default memory card
at `$XDG_DATA_HOME/gt4recomp/gt4.ps2` (or
`~/.local/share/gt4recomp/gt4.ps2`).

The default disc comes from the repo's `gt4` package. With a local disc image,
override the package's `image` argument. The extracted `CORE.GT4` must match
the fork's USA v2.00 file pin. The repository image matches that pin even
though its whole-disc hash differs from the fork's disc manifest.

Both packages share the source revision and update script. Build
`gt4recomp-launcher` for the fork's host CTest suite on Linux or macOS.
