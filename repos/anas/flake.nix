{
  description = "My personal NUR repository";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "i686-linux"
        "x86_64-darwin"
        "aarch64-linux"
        "armv6l-linux"
        "armv7l-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
    in
    {
      legacyPackages = forAllSystems (
        system:
        import ./default.nix {
          pkgs = import nixpkgs { inherit system; };
        }
      );
      packages = forAllSystems (
        system: nixpkgs.lib.filterAttrs (_: v: nixpkgs.lib.isDerivation v) self.legacyPackages.${system}
      );

      overlays.default = (import ./overlays).default;

      nixosModules.autolock = ./modules/autolock.nix;
      homeManagerModules.autolock = ./modules/autolock.nix;

      nixosModules.xsetwall = ./modules/xsetwall.nix;
      homeManagerModules.xsetwall = ./modules/xsetwall.nix;

      nixosModules.tailremote = ./modules/tailremote.nix;
      homeManagerModules.tailremote = ./modules/tailremote.nix;

      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShell {
            name = "nur";

            nativeBuildInputs = with pkgs; [
              # Nix
              nil
              nix-melt
              nix-output-monitor
              nix-tree
              nixpkgs-fmt

              # Shell
              shellcheck
              shfmt

              # GitHub Actions
              act
              actionlint

              # Misc
              jq
              fzf
              onefetch

              # Firefox add-on lock file updates
              curlMinimal
            ];

            shellHook = ''
              ${pkgs.git}/bin/git status .
              onefetch
            '';
          };
        }
      );
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
