{
  copyDesktopItems,
  date,
  grim,
  jq,
  kill,
  libnotify,
  makeDesktopItem,
  printf,
  sleep,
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
      date
      grim
      jq
      kill
      libnotify
      printf
      sleep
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
