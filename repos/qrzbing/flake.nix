{
  description = "My personal NUR repository";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs =
    { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      forAllSystems = lib.genAttrs lib.systems.flakeExposed;
      isAvailable =
        system: v:
        let
          platforms = v.meta.platforms or [ ];
          badPlatforms = v.meta.badPlatforms or [ ];
        in
        (platforms == [ ] || lib.meta.availableOn { inherit system; } v)
        && !(builtins.elem system badPlatforms);
      filterForSystem =
        system: attrs:
        let
          filtered = lib.mapAttrs (
            n: v:
            if (v.recurseForDerivations or false) then
              lib.recurseIntoAttrs (
                lib.filterAttrs (_: drv: lib.isDerivation drv && isAvailable system drv) v
              )
            else
              v
          ) attrs;
        in
        lib.filterAttrs (
          n: v:
          if n == "lib" || n == "nixosModules" || n == "overlays" then
            true
          else if lib.isDerivation v then
            isAvailable system v
          else
            true
        ) filtered;
    in
    {
      legacyPackages = forAllSystems (
        system:
        filterForSystem system (
          import ./default.nix {
            pkgs = import nixpkgs {
              inherit system;
              config = {
                allowUnfree = true;
                # Lanxin's bundled libcef.so and its Fcitx GTK2 IM module still require GTK2.
                problems.handlers."gtk+".broken = "ignore";
              };
            };
          }
        )
      );
      packages = forAllSystems (
        system: lib.filterAttrs (_: v: lib.isDerivation v) self.legacyPackages.${system}
      );
      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShellNoCC {
            packages = with pkgs; [
              cachix
              curl
              dpkg
              git
              jq
              just
              nix-update
              nodejs
              nvfetcher
              prefetch-npm-deps
              python3
            ];
          };
        }
      );
      nixosModules = import ./nixos-modules;
    };
}
