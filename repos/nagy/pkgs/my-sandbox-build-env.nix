{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  # Full NUR closure.  Required: modules/firefox.nix reads
  # nur.repos.rycee.firefox-addons.
  nur,
  localModule ? null,
  # Flake inputs for the modules, for example flakes.emacs-bruvtab.  Empty
  # means NIX_PATH-free fallback to builtins.getFlake inside each module.
  flakes ? { },
}:

let
  self = import ./.. { inherit pkgs nur; };
in
self.lib.mkBuildEnv {
  name = "my-sandbox-build-env";
  specialArgs = { inherit nur flakes; };
  # The same system configuration that flake.nixosConfigurations names.
  module = {
    imports = [
      (import ../configs/my-sandbox-build-env.nix { inherit pkgs; })
    ]
    ++ lib.optional (localModule != null) localModule;
  };
}
