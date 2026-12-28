{ pkgs ? import <nixpkgs> { } }:
{
  lap = pkgs.callPackage ./pkgs/lap { };
  aeri = pkgs.callPackage ./pkgs/aeri { };
  audio-relay = pkgs.callPackage ./pkgs/audio-relay { };
  synkopa = pkgs.callPackage ./pkgs/synkopa { };
  shutter-encoder = pkgs.callPackage ./pkgs/shutter-encoder { };
}
