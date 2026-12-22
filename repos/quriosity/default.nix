{ pkgs ? import <nixpkgs> { } }:

{
  # Modules/Overlays
  lib = import ./lib { inherit pkgs; }; # functions
  nixosModules = import ./nixos-modules; # NixOS modules
  homeModules = import ./home-modules; # Home Manager modules
  # darwinModules = { }; # nix-darwin modules
  # flakeModules = { }; # flake-parts modules
  overlays = import ./overlays; # nixpkgs overlays

  # Apps
  leshade = pkgs.callPackage ./pkgs/apps/leshade {};
  zen-browser = pkgs.callPackage ./pkgs/apps/zen-browser {};
  zen-twilight = pkgs.callPackage ./pkgs/apps/zen-browser/twilight.nix {};
  tabby = pkgs.callPackage ./pkgs/apps/tabby {};
  hyper = pkgs.callPackage ./pkgs/apps/hyper {};
  opennow = pkgs.callPackage ./pkgs/apps/opennow {};
  openide = pkgs.callPackage ./pkgs/apps/openide {};
  opendevelop = pkgs.callPackage ./pkgs/apps/opendevelop {};
  sharpide = pkgs.callPackage ./pkgs/apps/sharpide {};
  materialgram = pkgs.callPackage ./pkgs/apps/materialgram {};
  paintdotjs = pkgs.callPackage ./pkgs/apps/paintdotjs {};
  gmpublisher = pkgs.callPackage ./pkgs/apps/gmpublisher {};
  hammerpro = pkgs.callPackage ./pkgs/apps/hammerpro {};
  grab = pkgs.callPackage ./pkgs/apps/grab {};
  # Minecraft
  bol = pkgs.callPackage ./pkgs/apps/minecraft/bol {};
  olauncher = pkgs.callPackage ./pkgs/apps/minecraft/olauncher {};
  cinnabar = pkgs.callPackage ./pkgs/apps/minecraft/cinnabar {};
  horizon = pkgs.callPackage ./pkgs/apps/minecraft/horizon {};
  # Artcraft Suite
  artcraft-launcher = pkgs.callPackage ./pkgs/apps/artcraft-suite/artcraft-launcher {};
  anicraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/anicraft {};
  photocraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/photocraft {};
  vectorcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/vectorcraft {};
  filmcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/filmcraft {};
  lightcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/lightcraft {};
  pdfcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/pdfcraft {};
  effectcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/effectcraft {};
  designcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/designcraft {};
  figcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/figcraft {};
  wordcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/wordcraft {};
  soundcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/soundcraft {};
  deckcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/deckcraft {};
  cadcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/cadcraft {};
  gridcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/gridcraft {};
  texturecraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/texturecraft {};
  materialcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/materialcraft {};
  solidcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/solidcraft {};
  mailcraft = pkgs.callPackage ./pkgs/apps/artcraft-suite/mailcraft {};

  # Compatibility tools
  dwproton = pkgs.callPackage ./pkgs/compat-tools/dwproton {};
  proton-wineland = pkgs.callPackage ./pkgs/compat-tools/proton-wineland {};
  proton-wineland-v3 = pkgs.callPackage ./pkgs/compat-tools/proton-wineland { variant = "x86_64-v3"; };
  proton-cachyos = pkgs.callPackage ./pkgs/compat-tools/proton-cachyos {};
  proton-cachyos-v3 = pkgs.callPackage ./pkgs/compat-tools/proton-cachyos { variant = "x86_64-v3"; };

  # SDDM themes
  echo-sddm = pkgs.callPackage ./pkgs/themes/sddm/echo-sddm {};
  where-is-my-sddm-theme = pkgs.callPackage ./pkgs/themes/sddm/where-is-my-sddm-theme {};

  # GTK themes
  darkly-gtk = pkgs.callPackage ./pkgs/themes/gtk/darkly {};

  # some-qt5-package = pkgs.libsForQt5.callPackage ./pkgs/some-qt5-package { };
  # ...
}
