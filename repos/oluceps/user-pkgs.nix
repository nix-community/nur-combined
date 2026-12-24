{ pkgs, ... }:
with pkgs;
[
  # turbo
  eva
  paperback
  # termusic
  thunderbird
  amberol
  google-colab-cli
  nix-weather
  herdr-annotate-native-plugin
  # mako
  # qq
  # chromium
  # apotris
  # celeste
  # obsidian
  stellarium
  # celluloid
  # thiefmd
  # wpsoffice
  # fractal
  mari0
  discord
  # anyrun
  # factorio
  loupe
  geo
  fractal
  gedit
  teams-for-linux
  remmina
  # logseq
  # jetbrains.pycharm-professional
  # jetbrains.idea-ultimate
  # jetbrains.clion
  # jetbrains.rust-rover

  # bottles

  kooha # recorder

  typst
  zed-editor-fhs
  # blender-hip
  ruffle

  # fractal

  # yuzu-mainline
  # photoprism

  # virt-manager
  # xdg-utils
  hyfetch

  # microsoft-edge
  dosbox-staging
  meld
  # yubioath-flutter

  gimp
  imv

  veracrypt
  openpgp-card-tools
  tutanota-desktop

  # davinci-resolve
  # cava

  # wpsoffice-cn

  # sbctl
  qbittorrent

  protonmail-bridge

  koreader
  cliphist
  pcsc-tools
  ccid

  yubikey-manager
  canokey-manager

  # xdeltaUnstable

  # feeluown
  # feeluown-bilibili
  # # feeluown-local
  # feeluown-netease
  # feeluown-qqmusic

  # chntpw
  # libnotify

  # Perf
  # stress
  # s-tui

  # reader
  # calibre
  mdbook
  sioyek
  zathura
  foliate
  librum

  # file
  filezilla
  file
  lapce
  # cinnamon.nemo
  nautilus
  # gnome-boxes
  evince
  # zathura

  # social
  # discord
  # materialgram
  # (pkgs.symlinkJoin {
  #   name = "telegram-desktop-wayland";
  #   paths = [
  #     (pkgs.telegram-desktop.override {
  #       unwrapped = pkgs.telegram-desktop.unwrapped.overrideAttrs (old: {
  #         patches = (old.patches or [ ]) ++ [ ./tdesktop-focus.patch ];
  #       });
  #     })
  #   ];
  #   buildInputs = [ pkgs.makeWrapper ];
  #   postBuild = ''
  #     wrapProgram $out/bin/Telegram \
  #       --set QT_QPA_PLATFORM wayland
  #   '';
  # })
  telegram-desktop
  # thunderbird
  # fluffychat
  scrcpy

  alacritty
  rio
  appimage-run
  tofi
  # zoom-us
  # gnomecast
  tetrio-desktop

  # ffmpeg_7-full

  # foot

  brightnessctl

  fuzzel
  swaybg
  wl-clipboard
  # wf-recorder
  grim
  slurp

  tor-browser

  vial

  android-tools
  zellij
  # netease-cloud-music-gtk
  cmatrix
  # kotatogram-desktop
  # krita
  nmap
  lm_sensors

  pamixer
  ncpamixer
  # texlive.combined.scheme-full
  vlc
  # bluedevil
  prismlauncher
  rnote
]
++ (with pkgs; [ fluent-icon-theme ])
++ [
  (writeTextFile {
    name = "index.theme";
    destination = "/share/icons/default/index.theme";
    # Set name in icons theme, for compatibility with AwesomeWM etc. See:
    # https://github.com/nix-community/home-manager/issues/2081
    # https://wiki.archlinux.org/title/Cursor_themes#XDG_specification
    text = ''
      [Icon Theme]
      Name=Default
      Comment=Default Cursor Theme
      Inherits=Bibata-Modern-Ice
    '';
  })
]
