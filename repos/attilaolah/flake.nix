{
  description = "Attila's NUR packages";

  inputs = {
    nixpkgs.url = "nixpkgs/master";
    nixpkgs-patcher.url = "github:gepbird/nixpkgs-patcher";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # mcp-atlassian and its Python dependencies
    nixpkgs-patch-pr-567590-1 = {
      url = "https://github.com/NixOS/nixpkgs/commit/0ddcd3551ef4a0a8b15a5a33812f84edb937e686.patch?full_index=1";
      flake = false;
    };
    nixpkgs-patch-pr-567590-2 = {
      url = "https://github.com/NixOS/nixpkgs/commit/173a72d5ae097ab2fa3093e39698167723516dc2.patch?full_index=1";
      flake = false;
    };
    nixpkgs-patch-pr-567590-3 = {
      url = "https://github.com/NixOS/nixpkgs/commit/098773d83af20d256514af5c70430a3e9a14b7fe.patch?full_index=1";
      flake = false;
    };
    nixpkgs-patch-pr-567590-4 = {
      url = "https://github.com/NixOS/nixpkgs/commit/620c978436c30207e9208ce2d38e6855fbd6f6fd.patch?full_index=1";
      flake = false;
    };
    nixpkgs-patch-pr-567590-5 = {
      url = "https://github.com/NixOS/nixpkgs/commit/8e6fcb3334edf8ddfb9b09dcbec67d24d4dc44f9.patch?full_index=1";
      flake = false;
    };

    # python3Packages.qrcode: 8.2 -> 8.3.1
    nixpkgs-patch-pr-607676 = {
      url = "https://github.com/NixOS/nixpkgs/commit/edd8aae09a6eda4a3b9dab11f58bc9801e043517.patch?full_index=1";
      flake = false;
    };

    # python3Packages.fastmcp: disable broken test on darwin
    nixpkgs-patch-pr-609804 = {
      url = "https://github.com/NixOS/nixpkgs/commit/1ecfaea2ac08f45409842e0ef978e79943bc255d.patch?full_index=1";
      flake = false;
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
