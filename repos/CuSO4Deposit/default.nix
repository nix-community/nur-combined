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

  fcitx5-voice-input = pkgs.callPackage ./pkgs/fcitx5-voice-input { };
  ncm-cli = pkgs.callPackage ./pkgs/ncm-cli { };
  racket-language-server = pkgs.callPackage ./pkgs/racket-language-server { };
  scrcpy-connect = pkgs.callPackage ./pkgs/scrcpy-connect { };
  # some-qt5-package = pkgs.libsForQt5.callPackage ./pkgs/some-qt5-package { };
  # ...
}
// pkgs.lib.optionalAttrs (pkgs ? sherpa-onnx) {
  # The local-backend variant needs nixpkgs' sherpa-onnx; only expose it where
  # that exists so the whole set still evaluates on older nixpkgs releases.
  fcitx5-voice-input-with-sherpa = pkgs.callPackage ./pkgs/fcitx5-voice-input {
    withSherpa = true;
  };
}
