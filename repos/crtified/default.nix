# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `modules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{ pkgs ? import <nixpkgs> { } }:

rec {
  # The `lib`, `modules`, and `overlays` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  modules = import ./modules; # NixOS modules
  overlays = import ./overlays; # nixpkgs overlays

  mfc_l2710dn = pkgs.callPackage ./pkgs/mfc_l2710dn { };
  hl_l2370dn = pkgs.callPackage ./pkgs/hl_l2370dn { };

  python3Packages = pkgs.lib.recurseIntoAttrs
    (pkgs.python3Packages.callPackage ./pkgs/python-pkgs { });

  # Expose the sslyze CLI as a regular application as well.
  sslyze = pkgs.python3Packages.toPythonApplication python3Packages.sslyze;

  # Vendored copy of a package that nixpkgs dropped, kept for its dependents.
  smarty4 = pkgs.callPackage ./pkgs/smarty4 { };

  self-service-password = pkgs.callPackage ./pkgs/self-service-password { inherit smarty4; };

  unflac = pkgs.callPackage ./pkgs/unflac { };

  respira = pkgs.callPackage ./pkgs/respira { };

  # Home Assistant custom component (domain: enpal_webparser), usable with
  # services.home-assistant.customComponents.
  enpal_webparser = pkgs.callPackage ./pkgs/enpal_webparser { };

  # Upstream source of Kalico, exposed separately so nix-update can bump the
  # version and hash (the `kalico` package itself builds from a prepared tree).
  kalico-src = import ./pkgs/kalico/source.nix { inherit (pkgs) fetchFromGitHub; };

  kalico = pkgs.callPackage ./pkgs/kalico {
    inherit (kalico-src) src version;
  };

  kalico-plugins = pkgs.callPackage ./pkgs/kalico/plugins { };
}
