{pkgs, ...}: {
  home-manager.sharedModules = [
    ({
      config,
      pkgs,
      ...
    }: {
      # EasyEffects service
      services.easyeffects.enable = true;

      # Ensure EasyEffects starts after PipeWire is ready
      systemd.user.services.easyeffects = {
        Unit = {
          After = ["pipewire.service" "wireplumber.service" "graphical-session.target"];
          Requires = ["pipewire.service"];
        };
        Service = {
          RestartSec = 5;
        };
      };

      # mpv settings live in ~/Configs/mpv as plain files, like the zed config.
      # Scripts (uosc, thumbfast, skipsilence) are installed by ~/Configs/mpv/install-scripts.sh.
      home.packages = [pkgs.mpv];
      xdg.configFile."mpv".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Configs/mpv";
    })
  ];

  # Flatpak
  services.flatpak.packages = [
    # Recording & Streaming
    "com.obsproject.Studio"
    # Streaming
    "com.stremio.Stremio"
    "io.moonfin.moonfin"
    # Cloud Storage
    "com.nextcloud.desktopclient.nextcloud"
  ];

  # Download manager for HTTP, video and BitTorrent; replaces qBittorrent.
  # Not on Flathub, so it is packaged from the upstream AppImage (pkgs/).
  environment.systemPackages = [pkgs.mister-download-manager-bin];
}
