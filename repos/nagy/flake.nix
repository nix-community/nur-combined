{
  description = "NUR packages of @nagy";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  # Outputs are assembled with flake-parts, same as the flakes below.
  inputs.flake-parts = {
    url = "github:hercules-ci/flake-parts";
    inputs.nixpkgs-lib.follows = "nixpkgs";
  };

  inputs.treefmt-nix = {
    url = "github:numtide/treefmt-nix";
    # One nixpkgs closure, no duplicates.
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # Full NUR closure.  Flake callers get it without a NIX_PATH lookup.
  inputs.nur = {
    url = "github:nix-community/NUR";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.flake-parts.follows = "flake-parts";
  };

  # Private dotfiles tree.  my-build-env needs it, and the tree is not a
  # flake, so it arrives as a plain source path.
  inputs.dot = {
    url = "github:nagy/dotfiles";
    flake = false;
  };

  outputs =
    inputs@{
      nixpkgs,
      flake-parts,
      treefmt-nix,
      nur,
      dot,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      lib = pkgs.lib;

      # Modules take these instead of calling builtins.getFlake.  Every
      # input that this file does not use directly goes to the modules.
      flakes = builtins.removeAttrs inputs [
        "self"
        "nixpkgs"
        "flake-parts"
        "treefmt-nix"
        "nur"
      ];

      # This repository registered as a repo inside the full NUR closure.
      nurPkgs = import nur.outPath {
        inherit pkgs;
        nurpkgs = pkgs;
        repoOverrides = {
          nagy = import ./. { inherit pkgs flakes; };
        };
      };
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ treefmt-nix.flakeModule ];
      systems = [ system ];

      # `lib` is not a per-system output, so it lives outside perSystem.
      flake.lib = import ./lib/nixos.nix { inherit pkgs; };

      # Modules are plain files, not directories with package.nix, so this
      # uses the same discovery as default.nix instead of
      # packagesFromDirectoryRecursive.
      flake.nixosModules = lib.listToAttrs (
        map (x: {
          name = lib.removeSuffix ".nix" (baseNameOf x);
          value = x;
        }) (lib.filesystem.listFilesRecursive ./modules)
      );

      # System configurations.  Each file in ./configs is a function of the
      # arguments a host needs, so the same file serves the flake and
      # default.nix.  Discovery matches modules/ above.
      flake.nixosConfigurations =
        lib.mapAttrs
          (
            name: file:
            nixpkgs.lib.nixosSystem {
              inherit system;
              specialArgs = {
                inherit flakes;
                nur = nurPkgs;
              };
              modules = [
                (import file {
                  inherit pkgs dot;
                  nur = nurPkgs;
                })
              ];
            }
          )
          (
            lib.listToAttrs (
              map (x: {
                name = lib.removeSuffix ".nix" (baseNameOf x);
                value = x;
              }) (lib.filesystem.listFilesRecursive ./configs)
            )
          );

      perSystem =
        { ... }:
        {
          # Reuse the single nixpkgs instance above instead of importing
          # another one for perSystem.
          _module.args.pkgs = pkgs;

          # NUR convention: the full attribute set that default.nix returns.
          # It carries lib, modules, python3Packages, emacsPackages,
          # my-build-env and the package sets that are not plain derivations.
          legacyPackages = import ./. {
            inherit
              pkgs
              flakes
              dot
              ;
            nur = nurPkgs;
          };

          # The flake schema wants derivations only. Discover the packages
          # with the same trick that default.nix uses, so no package name is
          # listed.
          packages = lib.packagesFromDirectoryRecursive {
            directory = ./pkgs/by-name;
            callPackage = pkgs.callPackage;
          };

          # treefmt-nix adds `formatter` and `checks.treefmt` from this.
          treefmt = {
            projectRootFile = "flake.nix";
            programs.nixfmt.enable = true;
            settings.excludes = [
              # Pre-existing unformatted files.  Format one, then drop its entry.
              "modules/nix.nix"
              "modules/shortcommands_common.nix"
              "modules/xcompose.nix"
            ];
          };
        };
    };
}
