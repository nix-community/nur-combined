# SZanko's Nur Repositories

**My personal [NUR](https://github.com/nix-community/NUR) repository**

[![Cachix Cache](https://img.shields.io/badge/cachix-szanko-blue.svg)](https://szanko.cachix.org)
![Build and populate cache](https://github.com/SZanko/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg)

## Updating packages

`scripts/update.sh` updates every package to its latest upstream version with
[nix-update](https://github.com/Mic92/nix-update). Packages with `unstable` in
their version follow the newest commit; all others follow the newest release.

```shell
scripts/update.sh --list               # show packages and how each is updated
scripts/update.sh                      # update everything
scripts/update.sh --commit --build     # one commit per package, build each
scripts/update.sh phantom knime        # only these packages
scripts/update.sh --inputs --commit    # also run `nix flake update`
```

Special cases (skips, extra nix-update flags, custom updaters and post-update
hooks) are configured at the top of the script.

The `Update packages` workflow runs the script every Monday (or manually, for
selected packages) and opens a pull request with one commit per package. Pull
requests opened with the default `GITHUB_TOKEN` don't trigger the build
workflow; add a personal access token with `contents` and `pull-requests`
write access as the `UPDATE_PR_TOKEN` secret to get CI on them.

## NixOS modules

### Phantom

```nix
{
  inputs.szanko.url = "github:szanko/nur-packages";

  outputs = { nixpkgs, szanko, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      modules = [
        szanko.nixosModules.phantom
        {
          services.phantom = {
            enable = true;
            domain = "wiki.example.org";
            nginx.enable = true;
            settings = {
              server.host = "127.0.0.1";
              instance.theme = "light";
              cache.enabled = true;
            };
          };
          services.nginx.virtualHosts."wiki.example.org" = {
            enableACME = true;
            forceSSL = true;
          };
        }
      ];
    };
  };
}
```

`services.phantom.settings` is written to Phantom's `config.yml` (including the
`instance.frontends` link rewrites, which have no environment variable). Use
`configFile` to supply your own file, and `environment` / `environmentFiles`
for overrides. The VM test runs with
`nix build .#checks.x86_64-linux.phantom-module`.

## Programs

### BSA Browser Cli
```shell
nix run github:szanko/nur-packages#bsa-browser-cli
```

### Clooj 
```shell
nix run github:szanko/nur-packages#clooj
```

### glojure
```shell
nix run github:szanko/nur-packages#glojure
```

### samloader
```shell
nix run github:szanko/nur-packages#samloader
```

### jakym
```shell
nix run github:szanko/nur-packages#jakym
```

### gogextract
```shell
nix run github:szanko/nur-packages#gogextract
```

### rgsstool
```shell
nix run github:szanko/nur-packages#rgsstool
```

### deflix-streamio
```shell
nix run github:szanko/nur-packages#deflix-streamio
```

