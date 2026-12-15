# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `modules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{ pkgs ? import <nixpkgs> { } }:

rec {
  # The `lib`, `modules`, and `overlay` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  modules = import ./modules; # NixOS modules
  overlays = import ./overlays; # nixpkgs overlays

  arzg-sema = pkgs.vscode-utils.buildVscodeMarketplaceExtension {
    mktplcRef = {
      name = "sema";
      publisher = "arzg";
      version = "1.12.1";
      hash = "sha256-GdybJA3G39F/alrrGruHhlQQ0KMx9IVATVagdw1oRvs=";
    };

    meta = {
      description = "Theme based on semantic code information";
      downloadPage = "https://marketplace.visualstudio.com/items?itemName=arzg.sema";
      homepage = "https://github.com/arzg/sema";
      license = pkgs.lib.licenses.mit;
      maintainers = [ pkgs.lib.maintainers.fliegendewurst ];
    };
  };

  diskgraph = pkgs.callPackage ./pkgs/diskgraph { };
  freqtop = pkgs.callPackage ./pkgs/freqtop { };
  jerboa-editor = pkgs.callPackage ./pkgs/jerboa-editor { };
  jerboa-studio = pkgs.callPackage ./pkgs/jerboa-studio { };
  map = pkgs.callPackage ./pkgs/map { };
  microsoft-ergonomic-keyboard = pkgs.callPackage ./pkgs/microsoft-ergonomic-keyboard {
    kernel = pkgs.linuxPackages_6_18.kernel;
    kernelModuleMakeFlags = pkgs.linuxPackages_6_18.kernelModuleMakeFlags;
  };
  oh-my-agentic-coder = pkgs.callPackage ./pkgs/oh-my-agentic-coder { };
  oh-my-agentic-coder-allowUDP = pkgs.callPackage ./pkgs/oh-my-agentic-coder {
    allowUDP = true;
  };
  openscad-snapshot = pkgs.callPackage ./pkgs/openscad-snapshot { };
  sddm-theme-utah = pkgs.callPackage ./pkgs/sddm-theme-utah { };
  thumbs = pkgs.callPackage ./pkgs/thumbs { };
  tmux-thumbs = pkgs.callPackage ./pkgs/tmux-thumbs {
    inherit (pkgs.tmuxPlugins) mkTmuxPlugin;
    inherit thumbs;
  };
}
