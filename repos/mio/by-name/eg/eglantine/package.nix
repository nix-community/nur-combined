{
  lib,
  pkgs,
  fetchFromGitHub,
}:
let
  version = "1.2.1";
  src = fetchFromGitHub {
    owner = "Eglantine-Community";
    repo = "Eglantine";
    tag = "v${version}";
    hash = "sha256-lTeYyEhDXZ0F8DxNE9QJWXoSXjQ/EYGufJ7EcCO8HNg=";
  };
  tools = import ./build-eden-emulator.nix { inherit lib pkgs; };
in
pkgs.callPackage ./upstream.nix {
  inherit src version;
  inherit (tools) buildEdenEmulator;
}
