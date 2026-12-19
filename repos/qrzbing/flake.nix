{
  description = "My personal NUR repository";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs =
    { self, nixpkgs }:
    let
      forAllSystems = nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed;
    in
    {
      legacyPackages = forAllSystems (
        system:
        import ./default.nix {
          pkgs = import nixpkgs {
            inherit system;
            config = {
              allowUnfree = true;
              # Lanxin's bundled libcef.so and its Fcitx GTK2 IM module still require GTK2.
              problems.handlers."gtk+".broken = "ignore";
            };
          };
        }
      );
      packages = forAllSystems (
        system: nixpkgs.lib.filterAttrs (_: v: nixpkgs.lib.isDerivation v) self.legacyPackages.${system}
      );
      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShellNoCC {
            packages = with pkgs; [
              cachix
              curl
              dpkg
              git
              jq
              just
              nix-update
              nodejs
              nvfetcher
              prefetch-npm-deps
              python3
            ];
          };
        }
      );
      nixosModules = import ./nixos-modules;
    };
}
