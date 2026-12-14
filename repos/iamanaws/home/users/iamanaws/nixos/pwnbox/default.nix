{
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ../../config/shell
    ../../config/shell/bash.nix
    ../../config/dunst
    ../../config/kitty.nix
    ../../config/hypr/hyprlock/hyprlock.nix
    ../../config/hypr/hyprland.nix
    ../../config/hypr/hyprpaper.nix
    ./waybar.nix
    ./browser.nix
  ];

  home = {
    packages = [ pkgs.pcmanfm ];
    sessionVariables.EDITOR = "vim";
    stateVersion = "24.11";
  };

  wayland.windowManager.hyprland.settings.codeEditor._var = lib.mkForce (lib.getExe pkgs.zed-editor);

  programs.home-manager.enable = true;

  systemd.user.startServices = "sd-switch";
}
