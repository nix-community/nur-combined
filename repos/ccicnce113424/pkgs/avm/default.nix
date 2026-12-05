{
  lib,
  stdenvAdapters,
  clangStdenv,
  callPackage,
}:
let
  adapters = [
    stdenvAdapters.useBaldLinker
  ];
  customStdenv = lib.pipe clangStdenv adapters;
in
callPackage ./package.nix { stdenv = customStdenv; }
