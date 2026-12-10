{
  inputs,
  lib,
  ...
}:

let
  name = "update";
in
{
  perSystem =
    { pkgs, ... }:
    let
      program = pkgs.writeShellApplication {
        inherit name;

        runtimeInputs = with pkgs; [
          git
          python3
        ];

        text = ''
          # Update scripts evaluate the `default.nix` of the current directory.
          cd "$(git rev-parse --show-toplevel)"

          # Pin `<nixpkgs>` for `packages-json.nix`, `shell.nix` and the
          # `default.nix` that update scripts evaluate. Also ignore the user's
          # overlays and config, which would otherwise be picked up from
          # `~/.config/nixpkgs`.
          export NIX_PATH=nixpkgs=${inputs.nixpkgs}:nixpkgs-overlays=${pkgs.emptyDirectory}
          export NIXPKGS_CONFIG=${pkgs.writeText "config.nix" "{ }"}

          packages_json=$(nix-build --no-out-link ${./packages-json.nix} --argstr root "$PWD" --argstr attrs "$*")

          # With `--keep-going`, `update.py` exits 0 even if updates fail.
          # Failed ones leave `<pname>.log` files in the root. These are
          # deliberately not gitignored so that they show up as untracked.
          python3 ${inputs.nixpkgs}/maintainers/scripts/update.py "$packages_json" --keep-going
        '';
      };
    in
    {
      apps.${name} = {
        program = lib.getExe program;
        meta.description = "Run the update scripts of this repository's packages";
      };
    };
}
