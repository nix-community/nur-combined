{
  imports = [ ../../shared/services/flatpak.nix ];

  programs.home-manager.enable = true;

  services.flatpak.packages = [
    "org.vinegarhq.Sober"
  ];

  systemd.user.startServices = "sd-switch";
  home.stateVersion = "24.05";
}
