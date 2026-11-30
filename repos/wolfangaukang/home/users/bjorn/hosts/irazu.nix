{
  inputs,
  pkgs,
  osConfig,
  localLib,
  lib,
  config,
  ...
}:

let
  inherit (inputs) self;
  displays = lib.importJSON "${self}/misc/displays.json";
  profiles = localLib.getNixFiles "${self}/home/users/bjorn/profiles/" [
    "music"
    "sway"
    "workstation"
  ];

in
{
  imports = profiles ++ [ "${self}/home/users/bjorn" ];

  gtk.gtk4.theme = null; # NOTE: Default behavior in 26.05

  home = {
    packages = with pkgs; [
      musescore
    ];
    persistence."/mnt/performance".directories = [
      "Ludoj"
      "Torrentoj"
      "VMs"
    ];
    stateVersion = "23.05";
  };

  personaj = {
    gaming =
      let
        customRetroarch = (
          pkgs.retroarch.withCores (
            cores: with cores; [
              mgba
              bsnes-mercury-performance
            ]
          )
        );
      in
      {
        enable = osConfig.profile.specialisations.gaming.indicator;
        enableProtontricks = true;
        extraPkgs = with pkgs; [
          heroic
          customRetroarch
        ];
      };
  };

  programs = {
    kitty.font.size = lib.mkForce 10;
    waybar.settings.mainBar.output = [ "DP-1" ];
  };

  wayland.windowManager.sway.config.output."${displays.ofi.id}".bg =
    "${config.home.homeDirectory}/.wallpaper.jpg fill";
}
