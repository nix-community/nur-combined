# ardia-cli

[Ardia](https://ardia.dev/cli/) command-line interface (`ardia`) packaged from
official GitHub release tarballs for `x86_64-linux`, `aarch64-linux`, and
`aarch64-darwin`.

For the browser itself on `x86_64-linux`, use the upstream flake
`github:ardia-browser/ardia`, which already bundles `ardia` and `ardia-cli`.
Do not install both on the same Linux system because both provide `bin/ardia`.

On macOS, `dontFixup` preserves upstream Developer ID code signing so Ardia's
control socket recognizes the binary without falling back to unsigned caller
handling.

## Usage

```sh
nix build -f . ardia-cli
./result/bin/ardia --version
./result/bin/ardia --help
```

## Maintenance

```sh
nix-shell --run 'just update ardia-cli'
nix-shell --run 'just check ardia-cli'
```
