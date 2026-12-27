{ lib, nur }:

let
  modifications = final: _prev: {
    # example = prev.example.overrideAttrs (oldAttrs: rec {
    # ...
    # });
    t3code = final.callPackage "${
      final.fetchFromGitHub {
        owner = "NixOS";
        repo = "nixpkgs";
        rev = "c822e509a4ddf4b84effe5fb862dcab2eea2b239";
        rootDir = "pkgs/by-name/t3/t3code";
        hash = "sha256-tNVV8WkyLX20uPGH8w8ZW6KB3iSS21FiEB0UiU2rN+w=";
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
