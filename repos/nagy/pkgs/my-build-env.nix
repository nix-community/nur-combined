{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  # Private dotfiles tree.  Supplies (pkgs.callPackage dot).bin and dot/emacs.
  dot,
  # Optional extra NixOS module, for example a host-specific one.
  localModule ? null,
}:

let
  self = import ./.. { inherit pkgs; };
in
self.lib.mkBuildEnv {
  # Names the build env, its env.sh and the store path wrapping both.
  name = "my-build-env";
  # Same system configuration that flake.nixosConfigurations.my-build-env
  # builds, so the environment cannot drift from it.
  module = {
    imports = [
      (import ../configs/my-build-env.nix { inherit pkgs dot; })
    ]
    ++ lib.optional (localModule != null) localModule;
  };
}
