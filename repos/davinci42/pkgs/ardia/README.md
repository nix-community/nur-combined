# ardia

[Ardia](https://ardia.dev) browser packaged from official GitHub release
archives for `x86_64-linux` and `aarch64-darwin`.

On Linux, the wrapper patches the bundled Chromium binaries, links the system
`vulkan-loader`, injects runtime libraries and desktop schemas, and enables
Wayland Ozone/IME flags when `NIXOS_OZONE_WL` and `WAYLAND_DISPLAY` are set.

On macOS, `dontFixup` preserves upstream Developer ID code signing and installs
`Applications/Ardia.app` without creating a `bin/ardia` entrypoint that would
collide with `ardia-cli`.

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
