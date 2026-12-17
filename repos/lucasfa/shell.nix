{
  pkgs ? import <nixpkgs> { },
}:
let
  nur = import ./default.nix { inherit pkgs; };
in
pkgs.mkShell {
  packages = [ nur.python-slimbook ];
}
