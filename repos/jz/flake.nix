{
  description = "NUR repository (jz) for Azzurro, Patina, rPGP, brb, dcr-wim, and gflex";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      legacyPackages = forAllSystems (
        system:
        import ./default.nix {
          pkgs = nixpkgs.legacyPackages.${system};
        }
      );

      packages = forAllSystems (
        system:
        nixpkgs.lib.filterAttrs (
          _: v: nixpkgs.lib.isDerivation v && nixpkgs.lib.meta.availableOn { inherit system; } v
        ) self.legacyPackages.${system}
      );

      overlays = import ./overlays;
      nixosModules = import ./nixos-modules;
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
