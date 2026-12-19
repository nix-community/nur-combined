{
  pkgs ? import <nixpkgs> { },
}:
let
  unpaxer = pkgs.callPackage ./unpaxer.nix { };
in
{
  inherit unpaxer;
  unpaxer-bridge = pkgs.callPackage ../nix/bridge.nix {
    inherit unpaxer;
    inherit (unpaxer) src version;
  };
}
