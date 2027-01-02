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

let
  claude-code = pkgs.callPackage ./pkgs/claude-code { };
  waywallen = pkgs.callPackage ./pkgs/waywallen { };
in
{
  # The `lib`, `modules`, and `overlays` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  modules = import ./modules; # NixOS modules
  overlays = import ./overlays; # nixpkgs overlays

  sysmon = pkgs.callPackage ./pkgs/sysmon { };
  guile-lsp-server = pkgs.callPackage ./pkgs/guile-lsp-server { };
  libmks = pkgs.callPackage ./pkgs/libmks { };
  chatgpt = pkgs.callPackage ./pkgs/chatgpt { };
  deepseek-harness = pkgs.callPackage ./pkgs/deepseek-harness { };
  inherit claude-code;
  claude-desktop = pkgs.callPackage ./pkgs/claude-desktop { inherit claude-code; };
  antigravity = pkgs.callPackage ./pkgs/antigravity { };
  muse-code = pkgs.callPackage ./pkgs/muse-code { };
  qoder-cli = pkgs.callPackage ./pkgs/qoder-cli { };
  qoder-cn = pkgs.callPackage ./pkgs/qoder-cn { };
  zcode = pkgs.callPackage ./pkgs/zcode { };
  tencent-docs = pkgs.callPackage ./pkgs/tencent-docs { };
  workbuddy = pkgs.callPackage ./pkgs/workbuddy { };
  sculta = pkgs.callPackage ./pkgs/sculta { };
  mark-shot = pkgs.callPackage ./pkgs/mark-shot { };
  inherit waywallen;
  waywallen-with-owe = waywallen.override { enableOpenWallpaperEngine = true; };
}
