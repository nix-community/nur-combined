{
  description = "Nix packages for Carbium's Solana services";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    in
    {
      packages = forAllSystems (
        system:
        import ./default.nix { pkgs = nixpkgs.legacyPackages.${system}; }
        // {
          default = self.packages.${system}.carbium;
        }
      );
    };
}
