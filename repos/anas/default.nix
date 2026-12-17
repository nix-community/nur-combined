# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `modules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{
  pkgs ? import <nixpkgs> { },
}:

{
  # The `lib`, `modules`, and `overlays` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  modules = import ./modules; # NixOS modules
  overlays = import ./overlays; # nixpkgs overlays

  firefox-addons = import ./pkgs/firefox-addons { inherit pkgs; };

  ducker = pkgs.callPackage ./pkgs/ducker { };
  lpl = pkgs.callPackage ./pkgs/lpl { };
  tokei-pie = pkgs.callPackage ./pkgs/tokie-pie {
    buildPythonApplication = pkgs.python3Packages.buildPythonApplication;
  };
  autolock = pkgs.callPackage ./pkgs/autolock { };
  guitar = pkgs.callPackage ./pkgs/guitar { };
  patent = pkgs.callPackage ./pkgs/patent { };
  proxelar = pkgs.callPackage ./pkgs/proxelar { };
  xsetwall = pkgs.callPackage ./pkgs/xsetwall { };
  disktree = pkgs.callPackage ./pkgs/disktree { };
  raddebugger = pkgs.callPackage ./pkgs/raddebugger { };
  drag = pkgs.callPackage ./pkgs/drag { };
  wtfi2 = pkgs.callPackage ./pkgs/wtfi2 { };
  lrcget = pkgs.callPackage ./pkgs/lrcget { };
  gitpane = pkgs.callPackage ./pkgs/gitpane { };
  budget-tracker = pkgs.callPackage ./pkgs/budget-tracker { };
  budget-tracker-tui = pkgs.callPackage ./pkgs/budget-tracker { }; # alias
  swpui = pkgs.callPackage ./pkgs/swpui { };
  flyline = pkgs.callPackage ./pkgs/flyline { };
  o2 = pkgs.callPackage ./pkgs/o2 { };
  typepper = pkgs.callPackage ./pkgs/typepper { };
  eprofiler-tui = pkgs.callPackage ./pkgs/eprofiler-tui { };
  toaster = pkgs.callPackage ./pkgs/toaster { };
  grimoire = pkgs.callPackage ./pkgs/grimoire { };
  therapist = pkgs.callPackage ./pkgs/therapist { };
  multi-scrobbler = pkgs.callPackage ./pkgs/multi-scrobbler { };
  tailremote = pkgs.callPackage ./pkgs/tailremote { };
  hylo = pkgs.callPackage ./pkgs/hylo {
    inherit (pkgs.swiftPackages)
      swift-corelibs-foundation
      swift-corelibs-libdispatch
      swift-foundation
      swift-foundation-icu
      ;
  };
  # some-qt5-package = pkgs.libsForQt5.callPackage ./pkgs/some-qt5-package { };
  # ...
}
