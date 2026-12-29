# Eglantine

Build with `nix build .#eglantine`, then run `./result/bin/eglantine`.

`upstream.nix`, `build-eden-emulator.nix` and `renhdrum.nix` are adapted from the
pinned upstream `nix/` recipes. The dependency manifest is read from the source
tree, and ccache is optional: the build disables it when its cache directory is
not writable. The package follows the newest release tag; `update.py` (wired as
`passthru.updateScript`) refreshes both the source and `cpmfile.json` from that
tag.

In-app updates are disabled; update this package through Nix.
