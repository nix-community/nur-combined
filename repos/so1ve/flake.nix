{
  description = "Ray's personal NUR repository";

  nixConfig = {
    extra-substituters = [ "https://cache.so1ve.dev" ];
    extra-trusted-public-keys = [
      "cache.so1ve.dev-1:SijyzF9iE/VZwMXgMpd/HrNX9iItDZ1tdiNdeGakQGY="
    ];
  };

  inputs = {
    bootvine.url = "git+https://codeberg.org/wvhulle/bootvine";

    nix-repin = {
      url = "github:so1ve/nix-repin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      bootvine,
      nix-repin,
      nixpkgs,
      treefmt-nix,
      ...
    }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = lib.genAttrs systems;
      pkgsFor = system: import nixpkgs { inherit system; };
      treefmtFor =
        system:
        treefmt-nix.lib.evalModule (pkgsFor system) {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true;
          settings.formatter.nixfmt.excludes = [
            "pkgs/*/source.nix"
            "pkgs/*/cargo-lock.nix"
            "pkgs/*/crx-source.nix"
            "pkgs/rea/frida.nix"
          ];
        };
      cachedFor =
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
        in
        lib.filterAttrs (
          _: package: lib.isDerivation package && lib.meta.availableOn pkgs.stdenv.hostPlatform package
        ) (import ./cached.nix { inherit bootvine lib pkgs; });
      repositoryFor =
        system:
        import ./default.nix {
          pkgs = pkgsFor system;
        };
    in
    {
      overlays.age = import ./pkgs/age/overlay.nix;
      overlays.default = final: _: {
        so1ve = (import ./default.nix { pkgs = final; }) // {
          cached = cachedFor final.stdenv.hostPlatform.system;
        };
      };

      homeModules = import ./home-modules;
      nixosModules = import ./nixos-modules;

      legacyPackages = forAllSystems (
        system:
        (repositoryFor system)
        // {
          cached = cachedFor system;
        }
      );

      packages = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
          repository = repositoryFor system;
        in
        lib.filterAttrs
          (_: package: lib.isDerivation package && lib.meta.availableOn pkgs.stdenv.hostPlatform package)
          (
            repository
            // repository.dsh-plugins
            // lib.mapAttrs' (name: plugin: lib.nameValuePair "yesplaymusic-plugin-${name}" plugin) (
              lib.filterAttrs (_: lib.isDerivation) repository.yesplaymusic-plugins
            )
            // {
              deepseek-harness-purge = pkgs.callPackage ./pkgs/dsh-plugins/purge-host.nix {
                deepseek-harness = repository.deepseek-harness;
              };

              dsh-plugins = pkgs.callPackage ./pkgs/dsh-plugins/collection.nix {
                deepseek-harness = repository.deepseek-harness;
              };

              yesplaymusic-plugins = pkgs.callPackage ./pkgs/yesplaymusic-plugins/collection.nix {
                inherit (repository) yesplaymusic;
              };
            }
          )
      );

      apps = forAllSystems (system: {
        update = nix-repin.apps.${system}.default;
      });

      formatter = forAllSystems (system: (treefmtFor system).config.build.wrapper);
    };
}
