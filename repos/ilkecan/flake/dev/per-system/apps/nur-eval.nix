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
      nur = pkgs.python3.pkgs.callPackage "${inputs.nur}/nur.nix" { };

      program = pkgs.writeShellApplication {
        inherit name;

        text = ''
          # NUR's CLI looks for `lib/evalRepo.nix` upward from the working
          # directory. The file is at the root of NUR's source, outside the
          # `ci` directory that the input points to.
          cd ${inputs.nur.sourceInfo}
          NIX_PATH=nixpkgs=${inputs.nixpkgs} exec ${lib.getExe' nur "nur"} eval ${self}
        '';
      };
    in
    {
      # TODO: remove once https://github.com/nix-community/NUR/pull/1301 is
      # included in the pinned revision
      # NUR's CLI package interpolates `glibcLocales`, which is null outside of
      # Linux with glibc.
      apps = lib.mkIf (pkgs.glibcLocales != null) {
        ${name} = {
          program = lib.getExe program;
          meta.description = "Evaluate this repository the way NUR does";
        };
      };
    };
}
