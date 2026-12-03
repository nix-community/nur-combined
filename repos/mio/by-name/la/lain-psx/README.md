# Lain PSX packages

- `lain-psx-launcher` builds the native client. On first launch, use its Setup tab to import your own two Redump disc dumps.
- `lain-psx` imports both Redump raw data-track BIN files during the Nix build and seeds them into the client data directory when launched.

Build the preloaded variant with absolute paths to your own BIN files:

```sh
LAIN_DISC1=/path/to/SLPS-01603.bin \
LAIN_DISC2=/path/to/SLPS-01604.bin \
nix build --impure .#lain-psx
```

The build runs the upstream `lain --import` command, which checks and identifies each disc. The images are included in the resulting local Nix store output. Do not publish that output or copy the images into the repository.
