{
  inputs,
  lib,
  self,
  ...
}:

let
  name = "nur-eval";
in
{
  perSystem =
    { pkgs, ... }:
    let
      # The same call as in NUR's `ci/flake.nix`, but with our `pkgs`.
      # `packages.nur` would instantiate a second `pkgs`.
      nur = pkgs.python3.pkgs.callPackage "${inputs.nur}/ci/nur.nix" { };

      program = pkgs.writeShellApplication {
        inherit name;

        text = ''
          # Run inside NUR's source because the CLI looks for `lib/evalRepo.nix`.
          cd ${inputs.nur}
          NIX_PATH=nixpkgs=${inputs.nixpkgs} exec ${lib.getExe' nur "nur"} eval ${self}
        '';
      };
    in
    {
      apps = {
        ${name} = {
          program = lib.getExe program;
          meta.description = "Evaluate this repository the way NUR does";
        };
      };
    };
}
