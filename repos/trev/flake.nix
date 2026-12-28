{
  description = "trev's nix repository";

  nixConfig = {
    extra-substituters = [
      "https://nix.trev.zip"
    ];
    extra-trusted-public-keys = [
      "trev:I39N/EsnHkvfmsbx8RUW+ia5dOzojTQNCTzKYij1chU="
    ];
  };

  inputs = {
    schema.url = "github:DeterminateSystems/flake-schemas";
    systems.url = "github:spotdemo4/systems";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    {
      schema,
      systems,
      nixpkgs,
      self,
    }:
    let
      systemPkgs = nixpkgs.lib.genAttrs (import systems) (
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        }
      );

      forEachSystem =
        function: nixpkgs.lib.genAttrs (import systems) (system: function system systemPkgs.${system});
    in
    {
      overlays = import ./overlays {
        inherit nixpkgs;
      };

      nixosModules = import ./modules {
        inherit nixpkgs;
      };

      schemas =
        schema.schemas
        // import ./schemas {
          inherit (nixpkgs) lib;
        };

      libs =
        forEachSystem (
          system: pkgs:
          import ./libs {
            inherit system pkgs;
          }
        )
        // {
          # mkFlake.override { ... } changes the arguments, like packageChecks = false
          mkFlake = nixpkgs.lib.makeOverridable (import ./libs/mkFlake) {
            inherit nixpkgs;
            systems = import systems;
            schemas = schema.schemas // import ./schemas { inherit nixpkgs; };
          };
        };

      packages = forEachSystem (
        system: pkgs:
        pkgs.lib.filterAttrs (_: package: pkgs.lib.meta.availableOn { inherit system; } package) (
          import ./packages {
            inherit system pkgs;
          }
        )
        # Kept out of the filter, since listing the package names would evaluate every
        # pinned flake, and with it nixpkgs for each of its cross platforms
        // import ./packages/get-flake.nix {
          inherit system pkgs;
          inherit (self.libs.${system}) getForgejoFlake;
        }
      );

      bundlers = forEachSystem (
        system: pkgs:
        import ./bundlers {
          inherit system pkgs;
        }
      );

      images = forEachSystem (
        system: pkgs:
        import ./images {
          inherit system pkgs;
        }
      );

      legacyPackages = forEachSystem (
        system: pkgs:
        import ./. {
          inherit nixpkgs system pkgs;
        }
      );

      devShells = forEachSystem (
        system: pkgs: {
          default = pkgs.mkShell {
            shellHook = self.packages.${system}.shellhook.ref;
            packages = with pkgs; [
              # nix
              nixd
              nixfmt
              statix
              deadnix

              # python
              ruff
              pyright

              # shell
              shellcheck

              vscode-json-languageserver # json
              yaml-language-server # yaml
              tombi # toml
              oxfmt # format

              # util
              treefmt
              nix-init
              nix-update
              gh
              forgejo-runner
              octoscan
              (pkgs.callPackage ./packages/fix-hash { })
              (pkgs.callPackage ./packages/fetch-hash { })
            ];
          };

          check = pkgs.mkShell {
            packages = with pkgs; [
              nix-fast-build
            ];
          };

          update = pkgs.mkShell {
            packages = with pkgs; [
              nix-update
              python3
              unzip
              (pkgs.callPackage ./packages/fix-hash { })
              (pkgs.callPackage ./packages/renovate { })
            ];
          };

          vulnerable = pkgs.mkShell {
            packages = with pkgs; [
              flake-checker # flake
              zizmor # actions
            ];
          };
        }
      );

      checks = forEachSystem (
        system: pkgs:
        let
          inherit (self.libs."${system}") mkChecks callChecks;
        in
        mkChecks {
          script-only = {
            packages = [ pkgs.patch ];
            script = "patch --version > /dev/null";
          };

          python = {
            root = ./.;
            filter = file: file.hasExt "py";
            packages = with pkgs; [
              ruff
              pyright
            ];
            script = ''
              ruff check
              pyright
            '';
          };

          actions-fj = {
            root = ./.forgejo/workflows;
            filter = file: file.hasExt "yaml";
            packages = with pkgs; [
              forgejo-runner
              zizmor
            ];
            script = ''
              forgejo-runner validate --workflow --path "$file"
              zizmor --offline "$file"
            '';
          };

          renovate-fj = {
            root = ./.forgejo;
            files = ./.forgejo/renovate.jsonc;
            packages = [
              (pkgs.callPackage ./packages/renovate { })
            ];
            script = ''
              renovate-config-validator renovate.jsonc
            '';
          };

          renovate-helper = {
            root = ./utils/renovate;
            packages = [ pkgs.python3 ];
            script = ''
              python -m unittest discover
            '';
          };

          nix-lint = {
            root = ./.;
            filter = file: file.hasExt "nix";
            packages = with pkgs; [
              statix
              deadnix
            ];
            script = ''
              statix check .
              deadnix --fail .
            '';
          };

          nix = {
            root = ./.;
            filter = file: file.hasExt "nix";
            packages = with pkgs; [
              nixfmt
            ];
            script = ''
              nixfmt --check "$file"
            '';
          };

          shell = {
            root = ./.;
            filter = file: file.hasExt "sh";
            packages = with pkgs; [
              shellcheck
            ];
            script = ''
              shellcheck "$file"
            '';
          };

          config = {
            root = ./.;
            filter =
              file:
              file.hasExt "json"
              || file.hasExt "jsonc"
              || file.hasExt "yaml"
              || file.hasExt "toml"
              || file.hasExt "md";
            packages = with pkgs; [
              oxfmt
            ];
            script = ''
              oxfmt --check
            '';
          };

          # applies the overlays to check what callChecks resolves check files against
          callChecks = callChecks ./libs/callChecks { inherit self; };
          mkAppImage = ./libs/mkAppImage;
          mkApps = ./libs/mkApps;
          # cross builds need the libs in pkgsCross and pkgsStatic too, which only the overlay provides
          mkBloodPackage = callChecks ./libs/mkBloodPackage { inherit self; };
          mkChecks = ./libs/mkChecks;
          mkFlake = callChecks ./libs/mkFlake { inherit self; };
          mkGleamPackage = ./libs/mkGleamPackage;
          mkGoModule = callChecks ./libs/mkGoModule { inherit self; };
          mkImage = ./libs/mkImage;
          mkNimPackage = callChecks ./libs/mkNimPackage { inherit self; };
          mkRustPackage = ./libs/mkRustPackage;
          mkSwiftPackage = ./libs/mkSwiftPackage;
          mkUvEnv = ./libs/mkUvEnv;
          mkUvPackage = ./libs/mkUvPackage;
          duckdb = ./packages/duckdb;
        }
        // pkgs.lib.mapAttrs' (
          name: value: pkgs.lib.nameValuePair ("package_" + name) value
        ) self.packages."${system}"
        //
          pkgs.lib.optionalAttrs
            (builtins.elem system [
              "x86_64-linux"
              "aarch64-linux"
            ])
            (
              pkgs.lib.mapAttrs' (name: value: pkgs.lib.nameValuePair ("image_" + name) value)
                self.images."${system}"
            )
      );

      formatter = forEachSystem (
        _system: pkgs:
        pkgs.treefmt.withConfig {
          configFile = ./treefmt.toml;
          runtimeInputs = with pkgs; [
            nixfmt
            ruff
            oxfmt
          ];
        }
      );
    };
}
