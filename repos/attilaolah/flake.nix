{
  description = "Attila's NUR packages";

  inputs = {
    nixpkgs.url = "nixpkgs/master";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {
    flake-parts,
    nixpkgs,
    self,
    ...
  }:
    flake-parts.lib.mkFlake {inherit inputs;} {
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];

      flake.overlays.default = (import ./lib/packages.nix).overlay;

      perSystem = {
        pkgs,
        system,
        ...
      }: let
        ciTools = with pkgs; [
          # Place the Python environment before tools which propagate another Python.
          (python316.withPackages (ps:
            with ps; [
              # keep-sorted start
              pexpect
              pytest
              pyupgrade
              types-pexpect
              # keep-sorted end
            ]))
          # keep-sorted start
          alejandra
          bash
          committed
          coreutils
          deadnix
          git
          gnugrep
          keep-sorted
          markdownlint-cli2
          prek
          prettier
          pyright
          ruff
          shellcheck
          statix
          taplo
          ty
          yamllint
          zizmor
          # keep-sorted end
        ];
      in {
        _module.args.pkgs = import nixpkgs {
          inherit system;
          overlays = [self.overlays.default];
        };

        formatter = pkgs.alejandra;

        devShells = {
          ci = pkgs.mkShell {
            buildInputs = ciTools;
          };

          default = pkgs.mkShell {
            buildInputs =
              ciTools
              ++ (with pkgs; [
                # keep-sorted start
                gh
                gh-actions-lock
                nvfetcher
                # keep-sorted end
              ]);
          };
        };
      };
    };
}
