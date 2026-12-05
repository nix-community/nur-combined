{
  description = "Personal packages";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixpak = {
      url = "github:nixpak/nixpak";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    linuxqq-wayland-fix = {
      url = "github:SHORiN-KiWATA/linuxqq-wayland-fix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpak,
      linuxqq-wayland-fix,
    }:
    let
      inherit (nixpkgs) lib;
      supportSystems = [
        "aarch64-linux"
        "x86_64-linux"
      ];
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          overlays = [
            self.overlays.default
            linuxqq-wayland-fix.overlays.default
          ];
          config = {
            allowUnfree = true;
            cudaSupport = true;
            # gtk2 will be removed because its final release 2.24.33 happened in December 2020.
            # see https://github.com/NixOS/nixpkgs/issues/410814
            problems.handlers = {
              "gtk+".broken = "ignore";
            };
          };
        };

      nixpakConfigurationsFrom =
        pkgs:
        let
          mkNixPak = nixpak.lib.nixpak {
            inherit pkgs;
            inherit (pkgs) lib;
          };
          callPak =
            config:
            mkNixPak {
              config = (if (with builtins; isPath config || isString config) then import else lib.id) config;
            };
        in
        import ./paks { inherit callPak; };
    in
    {
      apps = lib.genAttrs supportSystems (system: {
        update = {
          type = "app";
          program = "${self.legacyPackages.${system}.update}/bin/update";
        };
      });

      /**
        提供这样的属性集：
        nixpakConfigurations.<system>.<name> = <nixpak-configuration>
        NOTE: 这不在 flake outputs 的标准中
      */
      nixpakConfigurations = lib.genAttrs supportSystems (
        system: nixpakConfigurationsFrom (pkgsFor system)
      );

      /**
        提供这样的属性集：
        nixpakPackages.<system>.envs.<name> = <derivation>
        nixpakPackages.<system>.scripts.<name> = <derivation>
        NOTE: 这不在 flake outputs 的标准中
      */
      nixpakPackages = lib.genAttrs supportSystems (
        system:
        let
          paks = self.nixpakConfigurations.${system};
        in
        {
          envs = builtins.mapAttrs (_: pak: pak.config.env) paks;
          scripts = builtins.mapAttrs (_: pak: pak.config.script) paks;
        }
      );

      overlays.default =
        final: prev:
        import ./pkgs { pkgs = final; }
        // {
          paks = (prev.paks or { }) // nixpakConfigurationsFrom final;
        };

      legacyPackages = lib.genAttrs supportSystems (system: import ./pkgs { pkgs = pkgsFor system; });

      packages = lib.genAttrs supportSystems (
        system: lib.filterAttrs (_: lib.isDerivation) self.legacyPackages.${system}
      );
    };
}
