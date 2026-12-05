{
  pkgs ? import <nixpkgs> { },
}:
let
  inherit (pkgs) callPackage;
in
rec {
  auto = callPackage (
    { writeShellScriptBin }: writeShellScriptBin "auto" "until $@;do sleep 1;done"
  ) { };
  aim = callPackage ./aim { };
  baidunetdisk = callPackage ./baidunetdisk { };
  bilibili-tui = callPackage ./bilibili-tui { };
  electron_11-bin = callPackage ./electron_11-bin { };
  electron_11 = electron_11-bin;
  electron_22-bin = callPackage ./electron_22-bin { };
  electron_22 = electron_22-bin;
  fluent-cursors-theme = callPackage ./fluent-cursors-theme { };
  fluent-kvantum-theme = callPackage ./fluent-kvantum-theme { };
  fluent-plasma-theme = callPackage ./fluent-plasma-theme { };
  fluent-sddm-theme = callPackage ./fluent-sddm-theme { };
  gtkmm2 = callPackage ./gtkmm2 { };
  qodercli = callPackage ./qodercli { };
  ncm-api = callPackage ./ncm-api { };
  update = callPackage ./update { };
}
