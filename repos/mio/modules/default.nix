rec {
  # Add your NixOS modules here
  #
  # my-module = ./my-module;
  default = (
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        zfs-impermanence-on-shutdown
        darling
        wireguird
        razer-laptop-control
        miodroid
        droidloom
        one-api
        local-ai
        toshy
        cutefish
        cheip
      ];
    }
  );
  zfs-impermanence-on-shutdown = ./zfs-impermanence-on-shutdown.nix;
  darling = ./darling.nix;
  wireguird = ./wireguird.nix;
  razer-laptop-control = ./razer-laptop-control.nix;
  miodroid = ./miodroid.nix;
  droidloom = ../by-name/dr/droidloom/nixos-module.nix;
  one-api = ../by-name/on/one-api/nixos-module.nix;
  local-ai = ../by-name/lo/local-ai/module.nix;
  toshy = ../by-name/to/toshy/nixos-module.nix;
  cutefish = ./cutefish.nix;
  cheip = ./cheip.nix;
  cheip-os = ./cheip.nix;
}
