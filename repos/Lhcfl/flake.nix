{
  description = "Lhcfl's NUR packages";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = lib.genAttrs systems;
      pkgsFor = system: import nixpkgs { inherit system; };
      packagesFor = system: lib.filterAttrs (_: lib.isDerivation) self.legacyPackages.${system};
    in
    {
      legacyPackages = forAllSystems (system: import ./default.nix { pkgs = pkgsFor system; });

      packages = forAllSystems packagesFor;

      # `nix flake check` 会构建这里所有项，所以它就是 CI 的入口。
      checks = forAllSystems packagesFor;

      devShells = forAllSystems (system: {
        default = (pkgsFor system).mkShellNoCC {
          packages = [ (pkgsFor system).nvfetcher ];
        };
      });

      overlays.default = import ./overlay.nix;
    };
}
