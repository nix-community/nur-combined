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

      # DevEco requires a local login or installer archives.
      devEcoPackages =
        pkgs:
        let
          hdx = pkgs.callPackage ./pkgs/hdx { };
        in
        {
          inherit hdx;
          deveco-studio = pkgs.callPackage ./pkgs/deveco-studio { inherit hdx; };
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
        in
        lib.mapAttrs' (name: lib.nameValuePair "package-${name}") packages
        // lib.mapAttrs' (name: lib.nameValuePair "typora-${name}") packages.typora.tests
      );
    };
}
