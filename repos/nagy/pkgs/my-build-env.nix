{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  # Full NUR closure.  Required: modules/firefox.nix reads
  # nur.repos.rycee.firefox-addons.
  nur,
  # Private dotfiles tree.  Supplies (pkgs.callPackage dot).bin and dot/emacs.
  dot,
  # Optional extra NixOS module, for example a host-specific one.
  localModule ? null,
  # Extra flake inputs for a `localModule`.
  flakes ? { },
}:

let
  self = import ./.. { inherit pkgs nur; };
in
self.lib.mkBuildEnv {
  # Names the build env, its env.sh and the store path wrapping both.
  name = "my-build-env";
  # Module arguments the imported modules expect.
  specialArgs = { inherit nur flakes; };
  # Same system configuration that flake.nixosConfigurations.my-build-env
  # builds, so the environment cannot drift from it.
  module = {
    imports = [
      (import ../configs/my-build-env.nix { inherit pkgs nur dot; })
    ]
    ++ lib.optional (localModule != null) localModule;
  };
}
