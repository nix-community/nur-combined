{
  copyDesktopItems,
  gnugrep,
  makeDesktopItem,
  printf,
  static-nix-shell,
  wl-clipboard-rs,
  zenity,
}:
static-nix-shell.mkBash {
  pname = "sane-color-picker";
  srcRoot = ./.;
  packages = {
    inherit
      gnugrep
      printf
      wl-clipboard-rs
      zenity
      ;
  };
  nativeBuildInputs = [
    copyDesktopItems
  ];
  desktopItems = [
    (makeDesktopItem {
      name = "sane-color-picker";
      exec = "sane-color-picker";
      desktopName = "Color Picker";
    })
  ];
}
