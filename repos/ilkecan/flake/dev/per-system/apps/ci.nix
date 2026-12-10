{
  lib,
  ...
}:

let
  name = "ci";
in
{
  perSystem =
    { config, pkgs, ... }:
    let
      program = pkgs.writeShellApplication {
        inherit name;

        text = ''
          ${config.apps.nur-eval.program}
          ${config.apps.nix-fast-build.program}
        '';
      };
    in
    {
      apps.${name} = {
        program = lib.getExe program;
        meta.description = "Run what CI runs";
      };
    };
}
