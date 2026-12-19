# nur-packages

**Rinruna's personal [NUR](https://github.com/nix-community/NUR) repository**

[![Build](https://github.com/Rinruna/nur-packages/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/Rinruna/nur-packages/actions/workflows/build.yml)
[![Cachix Cache](https://img.shields.io/badge/cachix-rinruna-blue.svg)](https://rinruna.cachix.org)

## Packages

See https://nur.nix-community.org/repos/rinruna/

| Package | x86_64-linux | aarch64-linux | aarch64-darwin |
| --- | :---: | :---: | :---: |
| [`blender-npr-port`](https://github.com/bb-yi/blender) | ✅ (DLSS, unfree) | ✅ | ✅ |
| [`decky-loader`](https://github.com/SteamDeckHomebrew/decky-loader) | ✅ | ✅ | — |
| [`doona-web`](https://github.com/Zakkaus/doona) | ✅ | ✅ | — |
| [`honk-core`](https://github.com/daeuniverse/honk) | ✅ | ✅ | — |
| [`jmcomic-qt`](https://github.com/tonquer/JMComic-qt) | ✅ | — | — |
| [`nexacl`](https://github.com/Nexa-MC/NexaCL) | ✅ | — | — |
| [`open-orpheus`](https://github.com/YUCLing/open-orpheus) | ✅ | ✅ | — |

## NixOS module

The flake exports the packages as an overlay and the honk and Decky Loader
services as modules. Both read their package from `pkgs`, so the overlay from
this repository must be available to the `pkgs` that evaluates the modules.

### Add the flake input

Add the input in `flake.nix`:

```nix
inputs.nur-rinruna.url = "github:Rinruna/nur-packages";
```

Pass `inputs` to your configuration modules, for example with
`specialArgs = { inherit inputs; };`.

### Import the modules

`nixosModules.default` imports both service modules and a module that applies
`overlays.default`, so the packages resolve even if you do not manage
`nixpkgs.overlays` yourself:

```nix
{
  imports = [ inputs.nur-rinruna.nixosModules.default ];

  services.honkCore = {
    enable = true;
    configFile = "/home/user/honk/config.dae";
  };

  services.decky-loader = {
    enable = true;
    user = "user";
  };
}
```

If you already manage `nixpkgs.overlays`, import `nixosModules.modules` and
apply the same overlay yourself:

```nix
{ inputs, ... }:

{
  nixpkgs.overlays = [ inputs.nur-rinruna.overlays.default ];
  imports = [ inputs.nur-rinruna.nixosModules.modules ];

  services.honkCore.enable = true;
  services.decky-loader.enable = true;
}
```

Do not import `nixosModules.modules` without applying the overlay:
`pkgs.honk-core` and `pkgs.decky-loader` would be missing.
`nixosModules.honk` is kept as a compatibility alias for
`nixosModules.default`.

`configFile` is optional and defaults to `/etc/honk/config.dae`. Replace `user`
with your username; `~` is not expanded here. The path must be absolute, and the
file must already exist. The module does not create a configuration for you.

Decky Loader injects its frontend through Steam's CEF debugging port. Enable it
once as the user that runs Steam:

```console
$ touch ~/.steam/steam/.cef-enable-remote-debugging
```

Steam cannot disable this again without manual cleanup. Do not enable
`jovian.decky-loader` together with `services.decky-loader`: both define the
`decky-loader.service` unit.

## Cachix

```nix
substituters = [
  "https://rinruna.cachix.org"
];
trusted-public-keys = [
  "rinruna.cachix.org-1:6hJ7u0tZlBZfspUXFRflUOgu2gGOYu+3MLD6fZodKaI="
];
```
