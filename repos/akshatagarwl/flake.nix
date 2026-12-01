{
  description = "akshatagarwl's NUR packages: Rust and Go developer tools";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  outputs = {
    self,
    nixpkgs,
  }: let
    inherit (nixpkgs) lib;
    forAllSystems = lib.genAttrs lib.systems.flakeExposed;
  in {
    legacyPackages = forAllSystems (system:
      import ./default.nix {
        pkgs = import nixpkgs {inherit system;};
      });
    # Only the packages that build on each system.
    packages = forAllSystems (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in
      lib.filterAttrs (_: v: lib.isDerivation v && lib.meta.availableOn pkgs.stdenv.hostPlatform v)
      self.legacyPackages.${system});
    # Everything CI builds and caches: `nix build .#checks.<system>.all`.
    checks = forAllSystems (system: {
      all = nixpkgs.legacyPackages.${system}.linkFarmFromDrvs "all" (lib.attrValues self.packages.${system});
    });
    nixosModules = import ./nixos-modules;
    overlays = import ./overlays;
  };
}
