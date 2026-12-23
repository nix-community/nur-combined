{ lib, nur }:

let
  # This one contains whatever you want to overlay
  # You can change versions, add patches, set compilation flags, anything really.
  # https://nixos.wiki/wiki/Overlays
  modifications = final: prev: {
    # Avoid crashes and lost tabs during session restore with Forgetful Browsing.
    # https://github.com/brave/brave-browser/issues/63000
    brave =
      let
        version = "1.101.68";
        hashes = {
          x86_64-linux = "sha256-tCzUSlAAXEuul3nOY3YFEzZyLaPeBnL7UmDZxHKgyyU=";
          aarch64-linux = "sha256-bujs+Vv76fengSdbsXp6XHgdnwcmi6wyChqm9qZA2FE=";
        };
        system = prev.stdenv.hostPlatform.system;
      in
      if
        hashes ? ${system}
        && lib.versionAtLeast prev.brave.version "1.101.63"
        && lib.versionOlder prev.brave.version version
      then
        prev.brave.overrideAttrs (old: {
          inherit version;
          src = final.fetchurl {
            url = builtins.replaceStrings [ old.version ] [ version ] old.src.url;
            hash = hashes.${system};
          };
        })
      else
        prev.brave;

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
