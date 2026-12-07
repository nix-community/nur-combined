{ pkgs, ... }:
let
  bg = "backgrounds/nixos/nix-wallpaper-dracula.png";
  bgPath = "${pkgs.nixos-artwork.wallpapers.dracula}/share/${bg}";
  noproxy = cmd: "env -u http_proxy -u https_proxy -u ftp_proxy -u rsync_proxy -u all_proxy ${cmd}";
in
{
  home.packages = [ pkgs.swaybg ];
  xdg.dataFile."${bg}".source = bgPath;
  xdg.configFile."niri/config.kdl".source = ./niri.kdl;
  xdg.configFile."niri/qbittorrent-ipv6.sh".source = ./qbittorrent-ipv6.sh;
  xdg.mimeApps = {
    enable = true;
    defaultApplications."inode/directory" = "org.gnome.Nautilus.desktop";
  };
  services.swayidle =
    let
      # Niri
      display = status: "${pkgs.niri}/bin/niri msg action power-${status}-monitors";
      # AMD GPU PCIe link recovery after display wake
      sw = "/run/current-system/sw/bin";
      recover = "${sw}/sudo ${sw}/amdgpu-pcie-recover";
    in
    {
      enable = true;
      systemdTargets = [ "niri.service" ];
      timeouts = [
        {
          timeout = 300; # in seconds
          command = "${pkgs.libnotify}/bin/notify-send 'Locking in 60 seconds' -t 60000";
        }
        {
          timeout = 360;
          command = display "off";
          resumeCommand = (display "on") + "; " + recover;
        }
      ];
    };
  xdg.desktopEntries = {
    "chromium-browser" = {
      name = "Chromium (Custom)";
      genericName = "Web Browser";
      comment = "Access the Internet";
      exec = noproxy "chromium %U";
      icon = "chromium";
      terminal = false;
      startupNotify = true;
      categories = [
        "Network"
        "WebBrowser"
      ];
    };
    piliplus = {
      name = "PiliPlus";
      comment = "Third-party Bilibili client developed in Flutter";
      exec = noproxy "piliplus";
      icon = "piliplus";
      categories = [
        "Video"
        "AudioVideo"
      ];
    };
    "scrcpy" = {
      name = "scrcpy";
      genericName = "Android Remote Control";
      comment = "Display and control your Android device";
      exec = noproxy "scrcpy --video-bit-rate 16M --render-driver=opengl -f -S";
      icon = "scrcpy";
      terminal = false;
      categories = [
        "Utility"
        "RemoteAccess"
      ];
      startupNotify = false;
    };
    "com.heroicgameslauncher.hgl" = {
      name = "Heroic Games Launcher";
      exec = "env http_proxy=http://127.0.0.1:7890 https_proxy=http://127.0.0.1:7890 heroic %u";
      icon = "com.heroicgameslauncher.hgl";
      terminal = false;
      comment = "An Open Source Launcher for GOG, Epic Games and Amazon Games";
      mimeType = [
        "x-scheme-handler/heroic"
      ];
      categories = [
        "Game"
      ];
    };
  };
}
