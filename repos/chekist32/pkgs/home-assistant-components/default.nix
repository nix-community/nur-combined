{ pkgs }:
let
  callComponent = pkgs.home-assistant.python3Packages.callPackage;
in
{
  elkbledom = callComponent ./elkbledom/package.nix { };
  energa_my_meter = callComponent ./energa_my_meter/package.nix { };
}
