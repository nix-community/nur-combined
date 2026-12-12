# Eglantine

Build with `nix build .#eglantine`, then run `./result/bin/eglantine`.

`upstream.nix` and `build-eden-emulator.nix` are adapted from the pinned upstream
`nix/` recipes. Local changes disable the host ccache requirement, use the
adjacent dependency manifest without import-from-derivation. The package
follows the newest release tag; `update.py` (wired as `passthru.updateScript`)
refreshes both the source and `cpmfile.json` from that tag.

In-app updates are disabled; update this package through Nix.
