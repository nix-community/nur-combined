# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `nixosModules`, `homeModules`,
# `darwinModules`, `flakeModules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{
  pkgs ? import <nixpkgs> { },
}:

with pkgs;
let
  sources = import ./_sources/generated.nix {
    inherit
      fetchurl
      fetchgit
      fetchFromGitHub
      dockerTools
      ;
  };
in
rec {
  # The `lib`, `modules`, and `overlays` names are special
  lib = import ./lib { inherit (pkgs) lib; }; # functions
  nixosModules = import ./nixos-modules; # NixOS modules
  homeModules = import ./home-modules; # Home Manager modules
  overlays = import ./overlays; # nixpkgs overlays

  go-check = callPackage ./pkgs/go-check { };
  catp = callPackage ./pkgs/catp { };
  vodozemac-bindings-kazv = callPackage ./pkgs/vodozemac-bindings-kazv { };
  libkazv = callPackage ./pkgs/libkazv {
    inherit vodozemac-bindings-kazv;
    libcpr = pkgs.libcpr_1_10_5 or libcpr;
  };
  kazv = kdePackages.callPackage ./pkgs/kazv { inherit vodozemac-bindings-kazv libkazv; };
  nginxModules = callPackage ./pkgs/nginx/modules { };
  nginxStable =
    let
      nginxStable' = pkgs.nginxStable;
    in
    nginxStable'.override {
      modules =
        nginxStable'.modules ++ (with nginxModules; [ (http_proxy_connect nginxStable'.version) ]);
    };
  nginxMainline =
    let
      nginxMainline' = pkgs.nginxMainline;
    in
    nginxMainline'.override {
      modules =
        nginxMainline'.modules ++ (with nginxModules; [ (http_proxy_connect nginxMainline'.version) ]);
    };
  nginx = nginxStable;
  mpvScripts = callPackage ./pkgs/mpv/scripts { };
  anime4k = callPackage ./pkgs/anime4k { };
  yaziPlugins = callPackage ./pkgs/yazi/plugins { inherit sources; };
  telemikiya = callPackage ./pkgs/telemikiya { };
  librime-qjs = callPackage ./pkgs/librime-qjs { };
  librime =
    (pkgs.librime.override {
      plugins = [
        librime-qjs
        librime-lua
        librime-octagram
      ];
    }).overrideAttrs
      (oldAttrs: {
        meta = oldAttrs.meta // {
          broken = (oldAttrs.meta.broken or false) || librime-qjs.meta.broken;
        };
      });
  rime-moegirl = callPackage ./pkgs/rime-moegirl { source = sources.rime-moegirl; };
  rime-ice = callPackage ./pkgs/rime-ice { inherit sources; };
  rime-ice-unstable = rime-ice.override { isUnstable = true; };
  caddy = callPackage ./pkgs/caddy {
    inherit sources;
    inherit (pkgs) caddy;
  };
  pleroma = callPackage ./pkgs/pleroma {
    beamPackages = (beam28Packages.overrideScope or beam28Packages.extend) (
      self: _super: {
        elixir = self.elixir_1_19;
        rebar3 = self.rebar3WithPlugins { plugins = with self; [ pc ]; };
      }
    );
  };
  oli = callPackage ./pkgs/oli { };
  catppuccin = callPackage ./pkgs/catppuccin { inherit sources; };
  nix-package-versions = callPackage ./pkgs/nix-package-versions {
    source = sources.nix-package-versions;
  };
  lsp-ai = callPackage ./pkgs/lsp-ai { };
  zsh-smart-suggestion = callPackage ./pkgs/zsh-smart-suggestion { };
  nh = callPackage ./pkgs/nh {
    inherit (pkgs) nh;
    # update.nix imports nixpkgs with allowAliases = false, which drops the
    # throwing alias entirely; tryEval does not catch a missing attribute.
    nh-unwrapped =
      if pkgs ? nh-unwrapped && (builtins.tryEval pkgs.nh-unwrapped).success then
        pkgs.nh-unwrapped
      else
        null;
    source = sources.nh;
  };
  waypipe-darwin = callPackage ./pkgs/waypipe-darwin { };
  cocoa-way = callPackage ./pkgs/cocoa-way { inherit waypipe-darwin; };
  attic-client = callPackage ./pkgs/attic { inherit (pkgs) attic-client; };
  lazyrsync = callPackage ./pkgs/lazyrsync { };
  magpie = callPackage ./pkgs/magpie { };
  pgbot = callPackage ./pkgs/pgbot { };
  pgterm = callPackage ./pkgs/pgterm { inherit pgbot; };
  omnidiff = callPackage ./pkgs/omnidiff { };
}
