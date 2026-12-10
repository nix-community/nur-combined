{
  description = "My personal NUR repository";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.flake-parts.url = "github:hercules-ci/flake-parts";
  inputs.neocities-deploy = {
    url = "github:kugland/neocities-deploy";
    flake = false;
  };
  inputs.rpl = {
    url = "github:kugland/rpl";
    flake = false;
  };

  outputs =
    {
      self,
      flake-parts,
      ...
    }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ ./modules ];

      systems = [
        "x86_64-linux"
        "i686-linux"
        "aarch64-linux"
        "armv6l-linux"
        "armv7l-linux"
      ];

      perSystem =
        {
          lib,
          pkgs,
          system,
          ...
        }:
        {
          packages = lib.filterAttrs (_: lib.isDerivation) (
            import ./. {
              inherit pkgs system;
              srcs = { inherit (inputs) neocities-deploy rpl; };
            }
          );
        };
    };
}
