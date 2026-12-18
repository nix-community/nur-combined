{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  localModule ? null,
}:

let
  self = import ./.. { inherit pkgs; };
in
self.lib.mkBuildEnv {
  name = "my-sandbox-build-env";
  # The same system configuration that flake.nixosConfigurations names.
  module = {
    imports = [
      (import ../configs/my-sandbox-build-env.nix { inherit pkgs; })
    ]
    ++ lib.optional (localModule != null) localModule;
  };
}
