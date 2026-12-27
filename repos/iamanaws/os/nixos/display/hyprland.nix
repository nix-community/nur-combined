{
  services.xserver.enable = false;

  programs.hyprland.enable = true;

  # Hint Electron apps to use Wayland
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # Hyprlock handles fingerprints directly
  security.pam.services.hyprlock.fprintAuth = false;
}
