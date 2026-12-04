# nur-packages

**My personal [NUR](https://github.com/nix-community/NUR) repository**

[![Build and populate cache](https://github.com/bencromwell/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg)](https://github.com/bencromwell/nur-packages/actions/workflows/build.yml)
[![Cachix Cache](https://img.shields.io/badge/cachix-bencromwell-blue.svg)](https://bencromwell.cachix.org)

This repo is not registered in the community NUR yet, so the
`nur.repos.bencromwell.*` namespace is not available. Until it is, use it
directly as a flake input:

```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nur = {
      url = "github:bencromwell/nur-packages";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, nur, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      modules = [
        ({ pkgs, ... }: {
          environment.systemPackages = [
            nur.legacyPackages.${pkgs.stdenv.hostPlatform.system}.sshush
          ];
        })
      ];
    };
  };
}
```

Or in a Home Manager / devshell flake, add the same input and reference
`nur.legacyPackages.${system}.sshush` in `home.packages` / `packages`.

Without flakes, import the repo directly (uses the top-level `default.nix`):

```nix
# configuration.nix
{ pkgs, ... }:
let
  nur = import (builtins.fetchTarball "https://github.com/bencromwell/nur-packages/archive/main.tar.gz") { inherit pkgs; };
in
{
  environment.systemPackages = [ nur.sshush ];
}
```

or as a nixpkgs overlay via the top-level [overlay.nix](./overlay.nix):

```nix
nixpkgs.overlays = [
  (import ((builtins.fetchTarball "https://github.com/bencromwell/nur-packages/archive/main.tar.gz") + "/overlay.nix"))
];
# then: environment.systemPackages = [ pkgs.sshush ];
```

For local development: `nix-build -A sshush` or `nix build .#sshush` from
this repo.

## Packages

- `sshush` — SSH config management from YAML files, with groups
- `git-spruce` — CLI for sprucing up your local git, cleans out branches that have been merged upstream
