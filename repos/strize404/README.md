# Nur pkgs ❄️

My personal Nix packages, for use with flakes or as a [NUR](https://github.com/nix-community/NUR) repo.

📦 [My NUR repo](https://nur.nix-community.org/repos/strize404/)

## Packages

| Package                                                            | Description                       | License |
| ------------------------------------------------------------------ | --------------------------------- | ------- |
| [AudioRelay](https://audiorelay.net)                               | Stream audio between devices      | Unfree  |
| [shutter-encoder](https://github.com/paulpacifico/shutter-encoder) | Video/audio converter and encoder | Free    |
| [Aeri](https://github.com/grapedjuice/aeri) (formerly `ytm-rs`)    | YouTube Music client in Rust 🦀   | Free    |
| [Lap](https://github.com/julyx10/lap)                              | Offline-first photo manager       | Free    |

Platform: `x86_64-linux`

## Usage

### Try without installing

```sh
nix run github:strize404/nur-pkgs#aeri --no-write-lock-file
```

### Via NUR

Once [NUR](https://github.com/nix-community/NUR) is set up in your config, packages are available under `nur.repos.strize404`:

```nix
environment.systemPackages = [
  nur.repos.strize404.aeri
];
```

Browse everything on the [NUR package search](https://nur.nix-community.org/repos/strize404/).

### As a flake input

```nix
# flake.nix
inputs.nur-pkgs = {
  url = "github:strize404/nur-pkgs";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Then add the package to your Home Manager or NixOS config:

```nix
{ pkgs, inputs, ... }: {
  home.packages = [
    inputs.nur-pkgs.packages.${pkgs.stdenv.hostPlatform.system}.shutter-encoder
  ];
}
```

### As an overlay

```nix
nixpkgs.overlays = [ inputs.nur-pkgs.overlays.default ];
```

Packages are then available as `pkgs.audio-relay`, and so on.

## Unfree packages

Some packages here are unfree. The flake enables `allowUnfree` for its own
outputs. If you use the overlay, set `nixpkgs.config.allowUnfree = true;` in
your own config.

## License

Package definitions are MIT licensed. The packaged software keeps its own license.
