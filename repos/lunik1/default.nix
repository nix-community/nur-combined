{
  pkgs ? import <nixpkgs> { },
}:

with pkgs;

{
  amazing-marvin = callPackage ./pkgs/amazing-marvin { };
  asap-condensed = callPackage ./pkgs/asap-condensed { };
  bach = callPackage ./pkgs/bach { };
  deltoid = callPackage ./pkgs/deltoid { };
  doukutsu-rs = callPackage ./pkgs/doukutsu-rs { };
  efficient-compression-tool = callPackage ./pkgs/efficient-compression-tool { };
  firefox-second-sidebar = callPackage ./pkgs/firefox-second-sidebar { };
  fx-autoconfig = callPackage ./pkgs/fx-autoconfig { };
  fsrcnnx-x2-8-0-4-1 = callPackage ./pkgs/mpv-shaders/fsrcnnx { variant = "8-0-4-1"; };
  fsrcnnx-x2-16-0-4-1 = callPackage ./pkgs/mpv-shaders/fsrcnnx { variant = "16-0-4-1"; };
  krig-bilateral = callPackage ./pkgs/mpv-shaders/krig-bilateral { };
  ls-colors = callPackage ./pkgs/ls-colors { };
  scanverdict = callPackage ./pkgs/scanverdict { };
  ssim-downscaler = callPackage ./pkgs/mpv-shaders/ssim-downscaler { };
  ssim-super-res = callPackage ./pkgs/mpv-shaders/ssim-super-res { };
  thelounge-theme-zenburn = callPackage ./pkgs/thelounge-theme-zenburn { };
  trash-d = callPackage ./pkgs/trash-d { };
  xcompose = callPackage ./pkgs/xcompose { };
  myosevka = lib.recurseIntoAttrs (callPackage ./pkgs/myosevka/default.nix { });
}
