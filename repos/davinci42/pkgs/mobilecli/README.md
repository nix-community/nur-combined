# mobilecli

[Mobile Next](https://github.com/mobile-next/mobilecli) universal CLI
(`mobilecli`) for controlling iOS and Android devices, packaged from official
GitHub release archives for `x86_64-linux`, `aarch64-linux`, and
`aarch64-darwin`.

## Usage

```sh
nix build -f . mobilecli
./result/bin/mobilecli --version
./result/bin/mobilecli --help
```

## Maintenance

```sh
NIXPKGS_ALLOW_UNFREE=1 nix-shell --run 'just update mobilecli'
NIXPKGS_ALLOW_UNFREE=1 nix-shell --run 'just check mobilecli'
```
