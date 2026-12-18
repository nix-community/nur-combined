{
  description = "My personal NUR repository";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      # Everything here is Linux-only
      forAllSystems = lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
      ];
      # nixpkgs with our overlays, once per system
      pkgsFor = forAllSystems (
        system:
        import nixpkgs {
          inherit system;
          overlays = builtins.attrValues (import ./overlays);
        }
      );
    in
    {
      legacyPackages = forAllSystems (system: import ./default.nix { pkgs = pkgsFor.${system}; });
      packages = forAllSystems (
        system: lib.filterAttrs (_: v: lib.isDerivation v) self.legacyPackages.${system}
      );
      # Modules import ../default.nix with the system's own pkgs: no overlay needed
      nixosModules = import ./modules;

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);

      # What `nix flake check` builds, besides evaluating every package.
      # Slimbooks are x86_64, and freefem is left out: it takes hours.
      checks.x86_64-linux = {
        # The kernel module, through the overlay, against the default kernel
        qc71 = pkgsFor.x86_64-linux.linuxPackages.qc71_slimbook_laptop;
        # A throwaway system with the NixOS module enabled
        slimbook-module =
          (lib.nixosSystem {
            modules = [
              self.nixosModules.slimbook
              {
                nixpkgs.hostPlatform = "x86_64-linux";
                hardware.slimbook = {
                  enable = true;
                  qc71.enable = true;
                };
                boot.loader.grub.enable = false;
                fileSystems."/" = {
                  device = "/dev/null";
                  fsType = "ext4";
                };
                system.stateVersion = "26.05";
              }
            ];
          }).config.system.build.toplevel;
      };

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [
              self.packages.${system}.python-slimbook
              # scripts/update.sh
              pkgs.jq
              pkgs.nix-update
              self.formatter.${system}
            ];
          };
        }
      );
    };
}
