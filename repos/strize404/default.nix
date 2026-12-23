{ pkgs ? import <nixpkgs> { } }:
{
  shutter-encoder = pkgs.callPackage ./pkgs/shutter-encoder { };
  aeri = pkgs.callPackage ./pkgs/aeri { };
  audio-relay = pkgs.callPackage ./pkgs/audio-relay { };
  lap = pkgs.callPackage ./pkgs/lap { };
}
