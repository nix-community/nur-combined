{
  description = "Rinruna's NUR packages";

  nixConfig = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];

    extra-substituters = [
      "https://rinruna.cachix.org"
      "https://nix-community.cachix.org"
    ];

    extra-trusted-public-keys = [
      "rinruna.cachix.org-1:6hJ7u0tZlBZfspUXFRflUOgu2gGOYu+3MLD6fZodKaI="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  inputs.nvfetcher = {
    url = "github:berberman/nvfetcher/0.8.1";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.flake-compat.follows = "";
  };

  outputs = { self, nixpkgs, nvfetcher }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      legacyPackages = forAllSystems (system: import ./default.nix {
        # blender-npr-port depends on the non-free NVIDIA DLSS SDK.
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
      });

      packages = forAllSystems (system:
        nixpkgs.lib.filterAttrs (_: value: nixpkgs.lib.isDerivation value)
          self.ciJobs.${system});

      # Everything CI should build; consumed by nix-fast-build in build.yml.
      # Packages whose meta.platforms do not include the system are skipped.
      ciJobs = forAllSystems (system:
        nixpkgs.lib.filterAttrs
          (_: value:
            nixpkgs.lib.isDerivation value
            && !(value.meta.broken or false)
            && nixpkgs.lib.meta.availableOn { inherit system; } value)
          self.legacyPackages.${system});

      apps = forAllSystems (system: {
        nvfetcher-bin = {
          type = "app";
          program = "${nvfetcher.packages.${system}.default}/bin/nvfetcher";
          meta.description = "nvfetcher source updater";
        };
      });

      overlays.default = import ./overlay.nix;

      nixosModules =
        let
          modules = {
            imports = [
              ./modules/decky-loader.nix
              ./modules/honk.nix
            ];
          };
          overlay = {
            nixpkgs.overlays = [ self.overlays.default ];
          };
        in
        {
          inherit modules overlay;

          # The service modules plus the overlay, for consumers that do not
          # apply `overlays.default` to their own `pkgs`.
          default = {
            imports = [
              modules
              overlay
            ];
          };

          # Compatibility alias for `default`.
          honk = {
            imports = [
              modules
              overlay
            ];
          };
        };
    };
}
