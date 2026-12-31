{
  description = "SZanko's NUR repository";
  inputs = {

    nixpkgs-2311.url = "https://channels.nixos.org/nixos-23.11/nixexprs.tar.xz"; 
    nixpkgs-2411.url = "https://channels.nixos.org/nixos-24.11/nixexprs.tar.xz"; 
    nixpkgs-2505.url = "https://channels.nixos.org/nixos-25.05/nixexprs.tar.xz"; 
    nixpkgs-2511.url = "https://channels.nixos.org/nixos-25.11/nixexprs.tar.xz"; 
    nixpkgs-2605.url = "https://channels.nixos.org/nixos-26.05/nixexprs.tar.zst";
    nixpkgs-2611.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    nixpkgs-unstable.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    pnpm2nix-nzbr = {
      url = "github:nzbr/pnpm2nix-nzbr";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    clj-nix.url = "github:jlesquembre/clj-nix";
  };
  outputs = { self, nixpkgs, nixpkgs-unstable, nixpkgs-2311, nixpkgs-2411, nixpkgs-2505, nixpkgs-2511, nixpkgs-2605, nixpkgs-2611, pnpm2nix-nzbr, clj-nix, ... }:
    let
      forAllSystems = nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed;
    in
    {
      legacyPackages = forAllSystems (system: 
        let
          pkgs = import nixpkgs {
            inherit system;
            config = {
              allowUnfree = true;
              allowUnsupportedSystem = true;
            };
          };
          pkgsUnstable = import nixpkgs-unstable { inherit system; };
          pkgs2311 = import nixpkgs-2311 { inherit system; };
          pkgs2411 = import nixpkgs-2411 { inherit system; };
          pkgs2505 = import nixpkgs-2505 { inherit system; };
          pkgs2511 = import nixpkgs-2511 { inherit system; };
          pkgs2605 = import nixpkgs-2605 { inherit system; };
          pkgs2611 = import nixpkgs-2611 { inherit system; };
        in
          import ./default.nix {
            inherit pkgs pkgs2311 pkgs2411 pkgs2505 pkgs2511 pkgs2605 pkgs2611 pkgsUnstable;
            cljNix = clj-nix;
      });
      packages = forAllSystems (system: nixpkgs.lib.filterAttrs (_: v: nixpkgs.lib.isDerivation v) self.legacyPackages.${system});

      nixosModules = import ./modules;

      checks = forAllSystems (system:
        self.packages.${system}
        // nixpkgs.lib.optionalAttrs (nixpkgs.lib.hasSuffix "-linux" system) {
          phantom-module = import ./tests/phantom.nix {
            pkgs = nixpkgs.legacyPackages.${system};
            phantomModule = self.nixosModules.phantom;
            phantomPackage = self.packages.${system}.phantom;
          };
        });
      devShells = forAllSystems (system:
        let
          pkgs = import nixpkgs-unstable {
            inherit system;
            config = {
              allowUnfree = true;
              allowUnsupportedSystem = true;
            };
          };
        in
        {
          default = pkgs.mkShell {
            name = "nur-packages-devshell";

            packages = with pkgs; [
              git
              nix
              nixfmt
              nil          
              statix
              deadnix
              direnv
              nix-init
              nix-update
              shellcheck
              nix-update

              just
              jq

              act
            ];

          };
        }
      );
    };
}
