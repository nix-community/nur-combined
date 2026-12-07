# ardia

[Ardia](https://ardia.dev) browser packaged from official GitHub release
tarballs for `x86_64-linux`.

The wrapper patches the bundled Chromium binaries, links the system
`vulkan-loader`, injects runtime libraries and desktop schemas, and enables
Wayland Ozone/IME flags when `NIXOS_OZONE_WL` and `WAYLAND_DISPLAY` are set.

## Usage

```sh
nix build -f . ardia
./result/bin/ardia
```

## Maintenance

```sh
nix-shell --run 'just update ardia'
nix-shell --run 'just check ardia'
```
