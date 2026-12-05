# nur-packages

**My personal [NUR](https://github.com/nix-community/NUR) repository**

[![Build and populate cache](https://github.com/bencromwell/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg)](https://github.com/bencromwell/nur-packages/actions/workflows/build.yml)
[![Cachix Cache](https://img.shields.io/badge/cachix-bencromwell-blue.svg)](https://bencromwell.cachix.org)

Packages are published through the community NUR under `nur.repos.bencromwell.*`.

## Usage

Add NUR as a flake input and reference packages under `nur.repos.bencromwell`:

```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, nur, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      modules = [
        ({ pkgs, ... }: {
          environment.systemPackages = [
            nur.legacyPackages.${pkgs.stdenv.hostPlatform.system}.repos.bencromwell.sshush
          ];
        })
      ];
    };
  };
}
```

Or apply NUR's overlay and use `pkgs.nur.repos.bencromwell.*`:

```nix
modules = [
  ({ pkgs, ... }: {
    nixpkgs.overlays = [ nur.overlays.default ];
    environment.systemPackages = [ pkgs.nur.repos.bencromwell.sshush ];
  })
];
```

In a Home Manager or devshell flake, use the same input with `nur.legacyPackages.${system}.repos.bencromwell.sshush`, or apply the overlay and use `pkgs.nur.repos.bencromwell.sshush`.

### Without flakes

Add NUR to `packageOverrides`:

```nix
{ pkgs, ... }:
{
  nixpkgs.config.packageOverrides = pkgs: {
    nur = import (builtins.fetchTarball "https://github.com/nix-community/NUR/archive/main.tar.gz") {
      inherit pkgs;
    };
  };

  environment.systemPackages = [ pkgs.nur.repos.bencromwell.sshush ];
}
```

### Direct from this repository

To use this repository without NUR, import it directly:

```nix
{ pkgs, ... }:
let
  nur = import (builtins.fetchTarball "https://github.com/bencromwell/nur-packages/archive/main.tar.gz") { inherit pkgs; };
in
{
  environment.systemPackages = [ nur.sshush ];
}
```

or as a flake input:

```nix
inputs.nur = {
  url = "github:bencromwell/nur";
  inputs.nixpkgs.follows = "nixpkgs";
};
# then: nur.legacyPackages.${system}.sshush
```

or as a nixpkgs overlay via the top-level [overlay.nix](./overlay.nix):

```nix
nixpkgs.overlays = [
  (import ((builtins.fetchTarball "https://github.com/bencromwell/nur-packages/archive/main.tar.gz") + "/overlay.nix"))
];
# then: environment.systemPackages = [ pkgs.sshush ];
```

For local development: `nix-build -A sshush` or `nix build .#sshush` from this repo.

## Packages

- `sshush`: SSH config management from YAML files, with groups
- `git-spruce`: CLI for sprucing up your local git, cleans out branches that have been merged upstream
