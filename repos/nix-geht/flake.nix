{
  description = "vifino's Nix repository - nix geht!";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  outputs = {
    self,
    nixpkgs,
  }: let
    systems = [
      "aarch64-linux"
      "x86_64-linux"
      "i686-linux"
      "aarch64-freebsd"
      "x86_64-freebsd"
      "i686-freebsd"
      "aarch64-darwin"
      "x86_64-darwin"
    ];
    forAllSystems = nixpkgs.lib.genAttrs systems;
    forLinuxSystems = nixpkgs.lib.genAttrs ["aarch64-linux" "x86_64-linux" "i686-linux"];

    nixpkgsFor = forAllSystems (system:
      import nixpkgs {
        inherit system;
        overlays = [self.overlays.default];
      });
  in {
    formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.alejandra);
    overlays.default = import ./pkgs;
    nixosModules = import ./modules;
    packages = forAllSystems (system: let
      pkgs = nixpkgsFor.${system};
    in
      self.overlays.default pkgs null);

    checks = forLinuxSystems (system: let
      pkgs = nixpkgsFor.${system};
      inherit (pkgs.testers) runNixOSTest;
    in {
      nje-ii = runNixOSTest {
        name = "nje-ii";
        imports = [./tests/nje-ii.nix];
      };
    });
  };
}
