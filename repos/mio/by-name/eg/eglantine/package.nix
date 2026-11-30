{
  lib,
  pkgs,
  fetchFromGitHub,
}:
let
  src = fetchFromGitHub {
    owner = "Eglantine-Community";
    repo = "Eglantine";
    rev = "2aae762fa7b89f305a90cbbfe7b1194af4a418f0";
    hash = "sha256-lrlujZRG1g5caw1hDHe4QcquTOMYTp1cxKjaH9r+keI=";
  };
  tools = import ./build-eden-emulator.nix { inherit lib pkgs; };
in
pkgs.callPackage ./upstream.nix {
  inherit src;
  version = "0.1.0-rc4-unstable-2026-11-29";
  inherit (tools) buildEdenEmulator;
}
