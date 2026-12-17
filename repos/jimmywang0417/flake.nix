{
  description = "JimmyWang0417 NUR packages";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs =
    { nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      pkgsFor = lib.genAttrs [ "x86_64-linux" ] (
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        }
      );
      forAllSystems = f: lib.mapAttrs (_: f) pkgsFor;
      publicPackages = pkgs: import ./pkgs { inherit pkgs; };

      # Keep locally licensed archives outside the public NUR/Cachix set.
      devEcoPackages =
        pkgs:
        let
          hdx = pkgs.callPackage ./pkgs/hdx { };
          archives = pkgs.callPackage ./pkgs/deveco-studio/archives.nix { inherit hdx; };
          deveco-command-line-tools = pkgs.callPackage ./pkgs/deveco-command-line-tools {
            inherit (archives) version;
            src = archives.cliZip;
          };
          inherit (deveco-command-line-tools) hdc;
        in
        {
          inherit hdx hdc deveco-command-line-tools;
          deveco-studio = pkgs.callPackage ./pkgs/deveco-studio {
            inherit hdx deveco-command-line-tools;
          };
          deveco-sdk = deveco-command-line-tools.sdk;
          deveco-emulator = deveco-command-line-tools.emulator;
          deveco-cli = pkgs.callPackage ./pkgs/deveco-cli { inherit deveco-command-line-tools; };
          deveco-testing-hypium = pkgs.callPackage ./pkgs/deveco-testing-hypium { inherit hdc; };
          deveco-code-plugin = pkgs.callPackage ./pkgs/deveco-plugins { pname = "deveco-code-plugin"; };
          deveco-ascf-plugin = pkgs.callPackage ./pkgs/deveco-plugins { pname = "deveco-ascf-plugin"; };
          ohpm-repo = pkgs.callPackage ./pkgs/ohpm-repo { };
        };
    in
    {
      legacyPackages = forAllSystems (pkgs: import ./default.nix { inherit pkgs; });
      packages = forAllSystems (pkgs: publicPackages pkgs // devEcoPackages pkgs);

      apps = forAllSystems (pkgs: {
        fetch-deveco = {
          type = "app";
          program = "${
            pkgs.callPackage ./pkgs/deveco-studio/fetch.nix {
              inherit (devEcoPackages pkgs) hdx;
            }
          }/bin/fetch-deveco";
          meta.description = "Download DevEco Studio archives with the local hdx login";
        };
      });

      overlays.default = final: prev: (import ./overlay.nix final prev) // devEcoPackages prev;
      nixosModules = import ./nixos-modules;

      checks = forAllSystems (
        pkgs:
        let
          packages = publicPackages pkgs;
          tools = devEcoPackages pkgs;
        in
        lib.mapAttrs' (name: lib.nameValuePair "package-${name}") packages
        // lib.mapAttrs' (name: lib.nameValuePair "typora-${name}") packages.typora.tests
        // {
          deveco-cli = tools.deveco-cli.tests.runtime;
          deveco-testing-hypium = tools.deveco-testing-hypium.tests.runtime;
        }
      );
    };
}
