{
  description = "Attila's NUR packages";

  inputs = {
    nixpkgs.url = "nixpkgs/master";
    nixpkgs-patcher.url = "github:gepbird/nixpkgs-patcher";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # python3Packages.ultralytics: 8.4.51 -> 8.4.271
    nixpkgs-patch-pr-609992-1 = {
      url = "https://github.com/NixOS/nixpkgs/commit/5d2b7aac54b1fa95f69cf0e4914afbb7496c0cf0.patch?full_index=1";
      flake = false;
    };
    nixpkgs-patch-pr-609992-2 = {
      url = "https://github.com/NixOS/nixpkgs/commit/c4db69b28e74f58c4430739aaa205d497350a0d0.patch?full_index=1";
      flake = false;
    };
    nixpkgs-patch-pr-609992-3 = {
      url = "https://github.com/NixOS/nixpkgs/commit/7152ace1e46a39a531888ae5664600f7cc763923.patch?full_index=1";
      flake = false;
    };
  };

  outputs = inputs @ {
    flake-parts,
    nixpkgs,
    nixpkgs-patcher,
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
        _module.args.pkgs =
          import (nixpkgs-patcher.lib.patchNixpkgs {
            inherit system inputs nixpkgs;
          }) {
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
