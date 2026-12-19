# Evaluates ./default.nix using the nixpkgs revision locked in ./flake.lock.
# Used by nix-update and local tooling so evaluation reads files directly from
# disk and works cleanly with Nix 2.35 lazy trees.
{
  system ? builtins.currentSystem,
  ...
}:
let
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  nixpkgsSrc = builtins.fetchTree lock.nodes.nixpkgs.locked;
  pkgs = import nixpkgsSrc {
    inherit system;
    config = {
      allowUnfree = true;
      # Lanxin's bundled libcef.so and its Fcitx GTK2 IM module still require GTK2.
      problems.handlers."gtk+".broken = "ignore";
    };
  };
in
import ../default.nix { inherit pkgs; }
