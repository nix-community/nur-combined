# Full graphical session
{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.abszero.profiles.graphical-full;
in

{
  imports = [ ./graphical.nix ];

  options.abszero.profiles.graphical-full.enable = mkEnableOption "graphical-full profile";

  config = mkIf cfg.enable {
    abszero = {
      profiles.graphical.enable = true;
      boot.plymouth.enable = true;
      virtualisation.act.enable = true;
      i18n.inputMethod.fcitx5.enable = true;
      services = {
        kanata.enable = true;
        printing.enable = true;
        rclone = {
          enable = true;
          enableFileSystems = true;
        };
      };
      programs = {
        steam.enable = true;
        wireshark.enable = true;
      };
    };

    nixpkgs.config.permittedInsecurePackages = [
      "firefox-esr-140-bin-unwrapped-140.17.0esr" # For zotero
      "ventoy-1.1.18" # Chronic
    ];

    hardware.keyboard.qmk.enable = true;

    virtualisation.waydroid.enable = true;

    services = {
      displayManager.noctalia-greeter = {
        enable = true;
        passwordlessSyncUsers = config.abszero.users.admins;
        settings = {
          appearance.hide_logo = true;
          idle.timeout = 600;
        };
      };
      flatpak.enable = true;
      protonmail-bridge.enable = true;
    };

    programs = {
      dconf.enable = true;
      kdeconnect.enable = true;
      nix-ld.enable = true;
      # FIXME: build failure
      # wisp.enable = true;
    };

    environment = {
      defaultPackages = [ ];
      systemPackages = with pkgs; [
        _7zip-zstd-rar
        anki-wayland
        aseprite
        ayugram-desktop
        decibels
        ffmpeg
        gh
        git-absorb
        git-secret
        godot
        goldendict-ng
        gpclient
        hyperfine
        inkscape
        inotify-tools
        intellij-idea
        kooha
        libreoffice-qt
        lutris
        minefair
        nautilus
        nudoku
        obsidian
        proton-pass
        proton-vpn
        showtime
        skills
        taisei
        tenacity
        tetrio-desktop
        vial
        ventoy-full
        vesktop
        vscode
        waydroid-helper
        waypipe
        wev
        wl-clipboard-rs
        xeyes
        yt-dlp
        ytmdesktop
        zotero
      ];
    };
  };
}
