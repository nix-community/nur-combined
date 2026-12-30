# Keeps an Alpine recovery image on the ESP, next to the generations that
# lanzaboote or systemd-boot installs.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.boot.alpineRecovery;
in
{
  imports = [
    ./boot-loader.nix
    ./console.nix
    ./contents.nix
    ./disks.nix
    ./image.nix
  ];

  options.boot.alpineRecovery = {
    enable = mkOption {
      type = types.bool;
      default = false;
      example = true;
      description = ''
        Whether to keep an Alpine recovery image on the EFI system partition.
        It is listed in the boot menu, runs from RAM and can unlock, mount and
        enter this host's NixOS.

        The image gives a root shell to anyone at the keyboard.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isx86_64;
        message = "boot.alpineRecovery only supports x86_64.";
      }
    ];
  };
}
