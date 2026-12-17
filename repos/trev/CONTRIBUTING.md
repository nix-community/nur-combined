# contributing

## requirements

- [nix](https://nixos.org/)

## getting started

```sh
nix develop
```

with [direnv](https://direnv.net/):

```sh
direnv allow
```

### format

```sh
nix fmt
```

### check

```sh
nix flake check
```

with [statix](https://github.com/oppiliappan/statix) and [deadnix](https://github.com/astro/deadnix):

```sh
statix check
deadnix --fail
```

### build

```sh
nix build .#<package>
```

### add a package

add the package to `packages/<package>/default.nix`, and call it from `packages/default.nix`. [nix-init](https://github.com/nix-community/nix-init) can write a first draft:

```sh
nix-init packages/<package>/default.nix
```

packages that also exist in nixpkgs, but are maintained here to track newer upstream releases, use a `-latest` suffix (e.g. `uv-build-latest`)

### update

packages are updated automatically every day by the `update` workflow, which runs [`utils/update`](utils/update)

### review

pull requests need an approval from pi or a maintainer to merge. pi reviews a pull request when it opens, and a push that changes it dismisses the approval. pi is asked again automatically after pushes by the `fix` job, the `update` workflow and Renovate; after your own pushes, re-request pi's review once the pull request is ready
