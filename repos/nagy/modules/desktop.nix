{
  config,
  pkgs,
  lib,
  ...
}:

let
  self = import ../. { inherit pkgs; };
in
{

  imports = [
    ./common.nix
    ./scanner.nix
    ./keyboard_layout.nix
    ./gtk.nix
    # ./fonts.nix
  ];

  services.xserver = {
    enable = true;
  };

  environment.sessionVariables.XAUTHORITY = "$" + "{XDG_RUNTIME_DIR}/Xauthority";

  # Almost all hosts should have this keymap
  console.keyMap = lib.mkDefault "de";

  # non-root access to the firmware of QMK keyboards
  # hardware.keyboard.qmk.enable = true;

  boot.kernelParams = [
    # https://github.com/lamikr/rocm_sdk_builder/issues/257#issuecomment-3355223605
    # this has worked; but maybe not needed after all
    "amdgpu.cwsr_enable=0"
  ];

  boot.kernel.sysctl = {
    # This allows a special scape key: alt+print+<key>
    # https://www.kernel.org/doc/html/latest/admin-guide/sysrq.html
    "kernel.sysrq" = 1;
  };

  console.useXkbConfig = true;

  environment.systemPackages = [
    pkgs.xcursorthemes
    pkgs.xwininfo
    pkgs.scrot
    self.nsxivBigThumbs
    pkgs.xclip
    pkgs.pulsemixer
    pkgs.poppler-utils # pdf utils
    pkgs.yt-dlp
    pkgs.age
    # `passage` has no dmenu support, but `pass.withExtensions` still tries to
    # wrap `passmenu` when dmenuSupport is enabled. Force it off for this env.
    (
      ((pkgs.pass.override { dmenuSupport = false; }).withExtensions.override {
        pass = pkgs.passage;
      })
        (subpkgs: [ subpkgs.pass-otp ])
    )
    pkgs.ssh-to-age
    (pkgs.zbar.override {
      withXorg = false;
      enableVideo = false;
    })
    pkgs.ffmpeg-full
    pkgs.pandoc
    # Spelling
    (pkgs.aspellWithDicts (ps: [
      ps.en
      ps.de
    ]))
    # for jinx-mode to set DICPATH
    pkgs.hunspellDicts.en-us
    pkgs.hunspellDicts.de-de
    pkgs.gh

    (pkgs.redshift.override { withGeolocation = false; })

    (pkgs.rclone.overrideAttrs {
      patches = pkgs.fetchpatch {
        url = "https://github.com/rclone/rclone/compare/master...nagy:rclone:mount-readonly.patch";
        hash = "sha256-b9LaD2K8psxCk65+6JH0c2deZUNq6L4YTlaQvxNE04c=";
      };
    })
  ]
  ++ (lib.optionals config.documentation.dev.enable [
    pkgs.man-pages
    pkgs.glibcInfo # info files for gnu glibc
    pkgs.csvkit
  ]);

  environment.sessionVariables.AGE_PQC_WARNINGS = "SILENCE_I_KNOW_ITS_NOT_SAFE";

  services.xserver = {
    dpi = lib.mkDefault 192;
    # Configure X11 window manager
    displayManager.startx.enable = true;
    enableTearFree = true;
    # logFile = "/dev/null"; # the default
    # windowManager.exwm.enable = true;
    # videoDrivers = [ "amdgpu" ];
    excludePackages = [ pkgs.xterm ];
    # https://askubuntu.com/questions/366308/how-to-make-xset-s-off-survive-a-reboot-12-04
    serverFlagsSection = ''
      Option "BlankTime" "5"
    '';
    # does not work yet
    # autoRepeatDelay = 260;
    # autoRepeatInterval = 40;
  };

  environment.sessionVariables = {
    # Zwingt ROCm die gfx1103 wie eine unterstützte gfx1100 RDNA3 Karte zu behandeln
    # Maybe no longer needed since https://github.com/NixOS/nixpkgs/pull/514731 has been merged.
    HSA_OVERRIDE_GFX_VERSION = "11.0.0";

    # for wayland compositors
    XKB_DEFAULT_LAYOUT = config.services.xserver.xkb.layout;
  };

  services.pulseaudio = {
    enable = lib.mkDefault true;
  };

  services.pipewire = {
    enable = lib.mkForce false;
  };

  programs.wireshark = {
    enable = true;
    # package = if config.services.xserver.enable then pkgs.wireshark else pkgs.wireshark-cli;
    # soon  https://github.com/NixOS/nixpkgs/pull/379179
    # usbmon = true;
  };

  environment.etc."X11/Xresources".text = ''
    *.background: #000000
    *.foreground: #ffffff
    Xcursor.size: 48
    Xcursor.theme: whiteglass
    ! naysayer color scheme for nsxiv (https://github.com/nickav/naysayer-theme.el):
    ! specific Nsxiv.* resources override the *.background / *.foreground wildcards
    Nsxiv.window.background: #062329
    Nsxiv.window.foreground: #d1b897
    Nsxiv.mark.foreground:   #0000ff
    Nsxiv.bar.background:    #0b3335
    Nsxiv.bar.foreground:    #d1b897
  '';

  environment.extraOutputsToInstall = [
    "dev"
    "bin"
    "info"
    "man"
    "devdoc"
    "out"
    "lib"
  ];

  users.users.user.extraGroups = [
    "video"
    "render"
  ];

  environment.etc."X11/xinit/xinitrc".text = ''
    set -e
    xset r rate 260 40
    [[ -f /etc/X11/Xresources ]] && xrdb /etc/X11/Xresources
    ${pkgs.unclutter-xfixes}/bin/unclutter &
    exec emacs
  '';

  # programs.gnupg = {
  #   # socket activation does not seem to be used. gnupg is starting an agent itself.
  #   # more info: https://discourse.nixos.org/t/how-to-make-gpg-use-the-agent-from-programs-gnupg-agent/11834/2
  #   # but also seems to be used. idk.
  #   # package = gnupg.override { guiSupport = false; };
  #   agent.enable = true;
  #   agent.settings = {
  #     default-cache-ttl = 34560000;
  #     max-cache-ttl = 34560000;
  #   };
  # };

  # Too large closure size
  services.speechd.enable = lib.mkForce false;

  # https://doc.qt.io/qt-6/highdpi.html#platform-details
  environment.sessionVariables.QT_USE_PHYSICAL_DPI = "1"; # for qt6
  # environment.sessionVariables.QT_SCALE_FACTOR = "2"; # for qutebrowser
}
