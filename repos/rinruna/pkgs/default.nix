# Package set exported by this repository; sources live in ../_sources.
{ pkgs ? import <nixpkgs> { config.allowUnfree = true; } }:

let
  fetchedSrc = pkgs.callPackage ../_sources/generated.nix { };
  doona-web = pkgs.callPackage ./doona-web { };
in

{
  blender-npr-port = pkgs.callPackage ./blender-npr-port { };
  decky-loader = pkgs.callPackage ./decky-loader { };
  inherit doona-web;
  honk-core = pkgs.callPackage ./honk-core { inherit doona-web; };
  jmcomic-qt = pkgs.callPackage ./jmcomic-qt { sources = fetchedSrc.jmcomic-qt; };
  nexacl = pkgs.callPackage ./nexacl { sources = fetchedSrc.nexacl; };
  open-orpheus = pkgs.callPackage ./open-orpheus { sources = fetchedSrc.open-orpheus; };
}
