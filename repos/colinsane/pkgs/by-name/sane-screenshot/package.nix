{
  copyDesktopItems,
  grim,
  jq,
  kill,
  libnotify,
  makeDesktopItem,
  printf,
  slurp,
  static-nix-shell,
  swappy,
  sway,
  wl-clipboard-rs,
}:
static-nix-shell.mkBash {
  pname = "sane-screenshot";
  srcRoot = ./.;
  packages = {
    inherit
      grim
      jq
      kill
      libnotify
      printf
      slurp
      swappy
      sway
      wl-clipboard-rs
      ;
  };
  nativeBuildInputs = [
    copyDesktopItems
  ];
  desktopItems = [
    (makeDesktopItem {
      name = "sane-screenshot";
      exec = "sane-screenshot";
      desktopName = "Interactive Screenshotter";
    })
  ];
}
