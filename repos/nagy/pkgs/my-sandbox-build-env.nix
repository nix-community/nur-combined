{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  # Full NUR closure.  Required: modules/firefox.nix reads
  # nur.repos.rycee.firefox-addons.
  nur,
  localModule ? null,
  # Extra flake inputs for a `localModule`.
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
