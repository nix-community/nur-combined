{
  config,
  lib,
  pkgs,
  ...
}:

let
  self = import ../. { inherit pkgs; };

  baseline =
    (import (pkgs.path + "/nixos/lib/eval-config.nix") {
      system = pkgs.stdenv.hostPlatform.system;
      modules = [
        { system.stateVersion = lib.mkDefault "26.05"; }
      ];
    }).config;

  env = self.lib.mkEnvFromConfig {
    inherit config baseline;
  };
in
{
  options.system.build = {
    buildEnv = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      internal = true;
      description = "Packages from {option}`environment.systemPackages` an empty configuration lacks, in one buildEnv.";
    };
    env = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      internal = true;
      description = "Like {option}`system.build.buildEnv`, plus the {file}`env.sh` that points a shell at it.";
    };
    envScript = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      internal = true;
      description = "{file}`env.sh`: PATH-style and session variables plus font setup of this system.";
    };
  };

  config.system.build = {
    inherit (env) buildEnv envScript;
    env = pkgs.buildEnv {
      name = "nixos-diff-env";
      paths = [
        env.buildEnv
        env.envScript
      ];
    };
  };
}
