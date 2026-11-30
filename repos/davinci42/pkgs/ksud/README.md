# ksud

[KernelSU](https://github.com/tiann/KernelSU) non-Android CLI (`ksud`) packaged
from official GitHub release binaries for `x86_64-linux`, `aarch64-linux` and
`aarch64-darwin`.

## Usage

```sh
nix build -f . ksud
./result/bin/ksud --version
./result/bin/ksud --help
```

## Maintenance

```sh
nix-shell --run 'just update ksud'
nix-shell --run 'just check ksud'
```
