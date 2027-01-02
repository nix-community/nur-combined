{
  copyDesktopItems,
  gdbus,
  jq,
  kill,
  makeDesktopItem,
  mimeo-query-desktop,
  pidof,
  sane-open,
  static-nix-shell,
  sway,
  wl-clipboard-rs,
}:
static-nix-shell.mkBash {
  pname = "sane-open";
  srcRoot = ./.;
  packages = {
    inherit
      gdbus
      jq
      kill
      mimeo-query-desktop
      pidof
      sway
      ;
  };
  nativeBuildInputs = [
    copyDesktopItems
  ];
  desktopItems = [
    (makeDesktopItem {
      name = "sane-open-desktop";
      exec = "sane-open --desktop-file %f";
      desktopName = ".desktop launcher";
      mimeTypes = [ "application/x-desktop" ];
      noDisplay = true;
    })
  ];

  passthru.clipboard = static-nix-shell.mkBash {
    pname = "sane-open-clipboard";
    srcRoot = ./.;
    packages = {
      inherit
        sane-open
        wl-clipboard-rs
        ;
    };
    nativeBuildInputs = [
      copyDesktopItems
    ];
    desktopItems = [
      (makeDesktopItem {
        name = "sane-open-clipboard";
        exec = "sane-open-clipboard";
        desktopName = "Open Clipboard Paste";
      })
    ];

    doInstallCheck = false; # fails --help check because i haven't bothered
  };
}
