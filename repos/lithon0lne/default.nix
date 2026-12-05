{
  pkgs ? import <nixpkgs> { },
}:
let
  self = pkgs.extend (final: prev: import ./pkgs { pkgs = final; });
in
import ./pkgs { pkgs = self; }
