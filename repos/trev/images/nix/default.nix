{ pkgs }:
let
  systems = {
    x86_64-linux = import ./amd64.nix { inherit (pkgs) dockerTools; };
    aarch64-linux = import ./arm64.nix { inherit (pkgs) dockerTools; };
  };
in
# other systems, like darwin, get the amd64 image. this doesn't warn, since nix
# flake check evaluates images on every system and CI aborts on warnings
(systems.${pkgs.stdenv.hostPlatform.system} or systems.x86_64-linux).overrideAttrs (
  _: prev: {
    passthru = (prev.passthru or { }) // {
      inherit (systems) x86_64-linux aarch64-linux;
    };
  }
)
