# nur

[Nix User Repository](https://github.com/nix-community/NUR) (`jz`) packaging
tagged releases for Linux:

| Package | Version | Description |
| --- | --- | --- |
| [`azzurro`](https://azzurro.blue/) | `0.4.1` | Open-source controller for BluOS players |
| [`brb`](https://brb.plus/) | `0.5.0` | Independent, mountable, encrypted Blu-ray backup discs |
| [`dcr-wim`](https://github.com/jzbz/dcr-wim) | `0.1.0` | Lightweight SPV compliance CLI for detecting Decred StakeShuffle CoinJoin deposits |
| [`gflex`](https://github.com/jzbz/gflex) | `0.4.1` | Program Werewolf VFLEX USB-C PD adapters over USB-MIDI |
| [`patina`](https://patina.video/) | `0.2.1` | Media player powered by mpv, with Jellyfin and YouTube clients |
| [`rpgp`](https://rpgp.app/) | `0.1.7` | OpenPGP certificate manager built with Rust, Sequoia, and Slint |

## Usage

### Via NUR

With [NUR](https://github.com/nix-community/NUR) configured in NixOS, Home
Manager, or `~/.config/nixpkgs/config.nix`, packages are available under
`pkgs.nur.repos.jz`:

```nix
environment.systemPackages = with pkgs.nur.repos.jz; [
  azzurro
  brb
  dcr-wim
  gflex
  patina
  rpgp
];
```

To install `gflex` together with its udev rule on NixOS, import the `gflex`
NixOS module (`nur.repos.jz.modules.nixos.gflex` with flakes):

```nix
{
  imports = [ nur.repos.jz.modules.nixos.gflex ];
  services.gflex.enable = true;
}
```

### Directly as a flake

Packages can also be run or installed directly without adding global NUR:

```sh
nix profile install github:jzbz/nur#patina
nix run github:jzbz/nur#gflex -- version
```

Or added as a flake input:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    jz-nur = {
      url = "github:jzbz/nur";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
}
```

The flake exposes `packages.<system>.<name>`, `overlays.default`, and
`nixosModules.gflex`.

## Maintenance

Each package defines `passthru.updateScript = nix-update-script { };`, so a
tagged release bump can be updated with:

```sh
nix-update --flake <package>
```
