# Nur pkgs ❄️

My personal Nix packages, for use with flakes or as a [NUR](https://github.com/nix-community/NUR)-style repo.

## Packages

| Package           | Description                                                         | License |
| ----------------- | ------------------------------------------------------------------- | ------- |
| `audio-relay`     | Stream audio between devices ([AudioRelay](https://audiorelay.net)) | Unfree  |
| `shutter-encoder` | Video/audio converter and encoder                                   | Unfree  |
| `ytm-rs`          | YouTube Music client                                                | Free    |

Platform: `x86_64-linux`

## Usage

### Try without installing

```sh
nix run github:strize404/nur-pkgs#ytm-rs --no-write-lock-file
```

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
