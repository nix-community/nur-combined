{
  lib,
  pkgs,
  fetchFromGitHub,
}:
let
  version = "1.1.0";
  src = fetchFromGitHub {
    owner = "Eglantine-Community";
    repo = "Eglantine";
    tag = "v${version}";
    hash = "sha256-zOQ7r5HCpWV2fmFC07AyzuEgv7nmFg91Fcz9vaBbt4o=";
  };
  tools = import ./build-eden-emulator.nix { inherit lib pkgs; };
in
pkgs.callPackage ./upstream.nix {
  inherit src version;
  inherit (tools) buildEdenEmulator;
}
