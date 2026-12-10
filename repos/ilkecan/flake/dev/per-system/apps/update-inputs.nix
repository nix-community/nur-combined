{
  lib,
  ...
}:

let
  name = "update-inputs";
in
{
  perSystem =
    { pkgs, ... }:
    let
      program = pkgs.writeShellApplication {
        inherit name;

        text = ''
          cd "$(git rev-parse --show-toplevel)"
          nix flake update
          nix flake update --flake ./flake/dev
        '';
      };
    in
    {
      apps.${name} = {
        program = lib.getExe program;
        meta.description = "Update the inputs of the main flake and the dev partition";
      };
    };
}
