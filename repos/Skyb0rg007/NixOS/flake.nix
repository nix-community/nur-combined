{
  description = "Nix packages";
  nixConfig = {
    extra-substituters = [ "https://skyenet.cachix.org" ];
    extra-trusted-public-keys = [ "skyenet.cachix.org-1:Pf1Kzvduw4vFW0jGH3Vvaxkv8RYk2EK5LyPzhpYBI5s=" ];
  };

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-update = {
      url = "github:Mic92/nix-update";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      git-hooks,
      nix-update,
    }:
    let
      inherit (nixpkgs) lib;
      allSystems = lib.systems.flakeExposed;
      defaultSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = lib.genAttrs allSystems;
      forDefaultSystems = lib.genAttrs defaultSystems;
      pkgsFor = forAllSystems (
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        }
      );
      prefixAttrKeys =
        prefix:
        lib.mapAttrs' (
          name: value: {
            name = "${prefix}-${name}";
            inherit value;
          }
        );
      isBuildable =
        system: v:
        let
          licenseFromMeta = v.meta.license or [ ];
          licenseList = if builtins.isList licenseFromMeta then licenseFromMeta else [ licenseFromMeta ];
        in
        lib.isDerivation v
        && !(v.meta.broken or false)
        && builtins.all lib.licenses.isRedistributable licenseList
        && lib.meta.availableOn pkgsFor.${system}.stdenv.hostPlatform v;
    in
    {
      lib = import ./lib.nix { inherit lib; };
      checks = forDefaultSystems (
        system:
        prefixAttrKeys "package" self.packages.${system}
        // prefixAttrKeys "devShell" self.devShells.${system}
        // {
          pre-commit-check = git-hooks.lib.${system}.run {
            src = ./.;
            hooks = {
              nixfmt.enable = true;
              editorconfig-checker.enable = true;
            };
          };
        }
      );
      devShells = forDefaultSystems (
        system:
        let
          pkgs = pkgsFor.${system};
        in
        {
          default = pkgs.mkShellNoCC {
            inherit (self.checks.${system}.pre-commit-check) shellHook;
            buildInputs = self.checks.${system}.pre-commit-check.enabledPackages;
            nativeBuildInputs = [
              pkgs.git
              pkgs.nix
              nix-update.packages.${system}.nix-update
              pkgs.nix-fast-build
              pkgs.zizmor
            ];
            env.NIX_CONFIG = "extra-experimental-features = nix-command flakes";
            env.NIX_PATH = "nixpkgs=flake:${nixpkgs}";
          };
        }
      );
      formatter = forDefaultSystems (system: pkgsFor.${system}.nixfmt-tree);
      legacyPackages = forAllSystems (
        system:
        import ./default.nix {
          pkgs = pkgsFor.${system};
          nix-update = nix-update.packages.${system}.nix-update;
        }
      );
      packages = forAllSystems (
        system: lib.filterAttrs (_: isBuildable system) self.legacyPackages.${system}
      );
      # Every package's passthru.tests, as <package>-<test>, except those
      # whose own meta.hydraPlatforms leaves the system out. Not part of `checks`,
      # since the dev shell would then evaluate all of the NixOS tests.
      packageTests = forDefaultSystems (
        system:
        let
          runsInCI = v: isBuildable system v && builtins.elem system (v.meta.hydraPlatforms or [ system ]);
          testsOf =
            prefix: pkgs:
            lib.concatMapAttrs (
              name: pkg:
              lib.optionalAttrs (runsInCI pkg) (
                prefixAttrKeys "${prefix}${name}" (lib.filterAttrs (_: runsInCI) (pkg.passthru.tests or { }))
              )
            ) pkgs;
          legacyPackages = self.legacyPackages.${system};
        in
        testsOf "" legacyPackages
        // testsOf "python3Packages-" legacyPackages.python3Packages
        // testsOf "tcl9Packages-" legacyPackages.tcl9Packages
      );
      hydraJobs = {
        inherit (self.packages) "x86_64-linux";
      };
      nixosModules = import ./modules/nixos {
        inherit lib;
        packagesFor = pkgs: self.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      };
    };
}
