{
  lib,
  pkgs,
  fetchFromGitHub,
}:
let
  version = "1.0.1";
  src = fetchFromGitHub {
    owner = "Eglantine-Community";
    repo = "Eglantine";
    tag = "v${version}";
    hash = "sha256-C4/FtR/1GVOkU/voEKndvUnU3mPiK1fwEam/nxYlSy8=";
  };
  tools = import ./build-eden-emulator.nix { inherit lib pkgs; };
in
pkgs.callPackage ./upstream.nix {
  inherit src version;
  inherit (tools) buildEdenEmulator;
}
