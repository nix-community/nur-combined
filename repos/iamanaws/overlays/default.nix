{ lib, nur }:

let
  # This one contains whatever you want to overlay
  # You can change versions, add patches, set compilation flags, anything really.
  # https://nixos.wiki/wiki/Overlays
  modifications = final: prev: {
    # example = prev.example.overrideAttrs (oldAttrs: rec {
    # ...
    # });
    t3code = final.callPackage "${
      final.fetchFromGitHub {
        owner = "NixOS";
        repo = "nixpkgs";
        rev = "663133eb7e52bcd205f2c38d0e9c37d5708c8c6c";
        rootDir = "pkgs/by-name/t3/t3code";
        hash = "sha256-eLdaj8FVqWKRXHouHJ/aT9SBmg6ILkgG2HAjFpyD1mc=";
      }
    }/package.nix" { };
  };

  # This one brings our custom packages from the 'pkgs' directory and makes
  # them available through both NUR repository paths.
  additions =
    final: prev:
    let
      repoOverrides.iamanaws = import ../pkgs { pkgs = final; };
    in
    repoOverrides.iamanaws
    // {
      nur =
        import nur {
          pkgs = final;
          nurpkgs = prev;
          inherit repoOverrides;
        }
        // repoOverrides;
    };
in
{
  inherit additions modifications;
  nur = final: prev: { inherit (additions final prev) nur; };
  default = lib.composeManyExtensions [
    additions
    modifications
  ];
}
