{
  description = "Collin Diekvoss Nix Configurations and NUR packages";

  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack) { overrides = args.tackOverrides or { }; };
      configurations = import ./configurations;
      # deployChecks is not platform-aware: it generates checks covering every
      # node in self.deploy, and those check derivations embed the outPaths of
      # every node's profile (via builtins.toJSON string context / script
      # interpolation), so they depend on *realizing* every profile path.
      # Without filtering, `nix flake check` on any host would try to build
      # all nodes' toplevels locally, failing on platform mismatches
      # (e.g. building x86_64-linux NixOS toplevels on aarch64-darwin).
      #
      # We therefore filter nodes to only those matching the check system.
      #
      # NOTE: if remote builders for all platforms are ever configured (e.g. a
      # linux builder on darwin hosts), this filter could be dropped so that a
      # single host validates every node. Until then, keep it.
      deploy-rs-checks = builtins.mapAttrs (
        system: deployLib:
        deployLib.deployChecks (
          self.deploy
          // {
            nodes = inputs.nixos-unstable.lib.filterAttrs (
              _: node:
              inputs.nixos-unstable.lib.all (profile: profile.path.system == system) (
                builtins.attrValues node.profiles
              )
            ) self.deploy.nodes;
          }
        )
      ) inputs.deploy-rs.lib;
    in
    inputs.flake-parts.lib.mkFlake { inputs = args // inputs; } (
      {
        config,
        moduleWithSystem,
        withSystem,
        ...
      }:
      {
        flake = {
          lib = import ./lib {
            lib = inputs.nixos-unstable.lib;
            inherit inputs;
          };
          nixosModules = import ./modules/nixos;
          homeModules = import ./modules/home;
          darwinModules = import ./modules/darwin;
          osModules = import ./modules/os;
          flakeModules = import ./modules/flake;
          modules = {
            nixos = self.nixosModules;
            darwin = self.darwinModules;
            flake = self.flakeModules;
            home = self.homeModules;
            os = self.osModules;
          };
          overlays = import ./overlays;
          nixosConfigurations = configurations.nixosConfigurations;
          darwinConfigurations = configurations.darwinConfigurations;
          homeConfigurations = configurations.homeConfigurations;

          # Deploy nodes are generated from `configurations`: every
          # nixos/darwin config becomes a node with inferred type, system,
          # hostname, and user. Standalone home-manager machines and other
          # exceptions live in `deployOverrides` below, which wins over the
          # generated set. Adding a standard host directory (see
          # `configurations/default.nix`) is enough to make it deployable.
          deploy.nodes =
            let
              configsFor =
                type:
                if type == "nixos" then
                  configurations.nixosConfigurations
                else if type == "darwin" then
                  configurations.darwinConfigurations
                else
                  configurations.homeConfigurations;
              configsAttr =
                type:
                if type == "nixos" then
                  "nixosConfigurations"
                else if type == "darwin" then
                  "darwinConfigurations"
                else
                  "homeConfigurations";
              mkNode =
                {
                  type,
                  system,
                  config,
                  hostname,
                  user,
                }:
                {
                  inherit hostname;
                  profiles.system = {
                    inherit user;
                    path = inputs.deploy-rs.lib.${system}.activate.${type} self.${configsAttr type}.${config};
                  };
                };
              autoNodes =
                type:
                builtins.mapAttrs (
                  name: _:
                  mkNode {
                    inherit type;
                    system = configurations.${configsAttr type}.${name}.pkgs.stdenv.hostPlatform.system;
                    config = name;
                    hostname = name;
                    user = "toyvo";
                  }
                ) (configsFor type);
              deployOverrides = {
                pixel10a = mkNode {
                  type = "home-manager";
                  system = "aarch64-linux";
                  config = "pixel10a";
                  hostname = "debian";
                  user = "droid";
                };
                # Same-name overrides pinning hostname to the pre-rename
                # name (output names are now directory-derived; SSH/DNS
                # aliases still use the old names).
                oracle-cloud = mkNode {
                  type = "nixos";
                  system = configurations.nixosConfigurations.oracle-cloud.pkgs.stdenv.hostPlatform.system;
                  config = "oracle-cloud";
                  hostname = "oracle-cloud-nixos";
                  user = "toyvo";
                };
                MacMini-Intel = mkNode {
                  type = "nixos";
                  system = configurations.nixosConfigurations.MacMini-Intel.pkgs.stdenv.hostPlatform.system;
                  config = "MacMini-Intel";
                  hostname = "MacMini-Intel-NixOS";
                  user = "toyvo";
                };
                # Deploys the MacBook-Pro NixOS config under a distinct node
                # name (MacBook-Pro itself is the darwin node, which wins
                # in the nixos // darwin merge).
                MacBook-Pro-NixOS = mkNode {
                  type = "nixos";
                  system = configurations.nixosConfigurations.MacBook-Pro.pkgs.stdenv.hostPlatform.system;
                  config = "MacBook-Pro";
                  hostname = "MacBook-Pro-NixOS";
                  user = "toyvo";
                };
                # Deploys the pixel10a NixOS config under a distinct node
                # name (pixel10a itself is the home-manager node above).
                pixel10a-nixos = mkNode {
                  type = "nixos";
                  system = configurations.nixosConfigurations.pixel10a.pkgs.stdenv.hostPlatform.system;
                  config = "pixel10a";
                  hostname = "pixel10a";
                  user = "toyvo";
                };
                steamdeck = mkNode {
                  type = "home-manager";
                  system = "x86_64-linux";
                  config = "steamdeck";
                  hostname = "steamdeck";
                  user = "deck";
                };
                # Deploys the steamdeck NixOS config under a distinct node
                # name (steamdeck itself is the home-manager node above).
                steamdeck-nixos = mkNode {
                  type = "nixos";
                  system = configurations.nixosConfigurations.steamdeck.pkgs.stdenv.hostPlatform.system;
                  config = "steamdeck";
                  hostname = "steamdeck-nixos";
                  user = "toyvo";
                };
              };
            in
            autoNodes "nixos" // autoNodes "darwin" // deployOverrides;
        };
        systems = inputs.nixos-unstable.lib.systems.flakeExposed;
        imports = [
          inputs.devshell.flakeModule
          inputs.flake-parts.flakeModules.easyOverlay
          inputs.treefmt-nix.flakeModule
        ];
        perSystem =
          {
            config,
            lib,
            pkgs,
            ekaPkgs,
            system,
            self',
            ...
          }:
          {
            _module.args = {
              pkgs = import inputs.nixos-unstable {
                inherit system;
                overlays = [
                  inputs.nixpkgs-esp-dev.overlays.default
                  inputs.nur.overlays.default
                  inputs.rust-overlay.overlays.default
                ];
                config = {
                  allowUnfree = true;
                  android_sdk.accept_license = true;
                };
              };
              ekaPkgs = import inputs.ekapkgs {
                inherit system;
                config.allowUnfree = true;
              };
            };

            treefmt = {
              programs = {
                nixfmt.enable = true;
                prettier.enable = true;
                yamlfmt.enable = true;
                mdformat.enable = true;
              };
            };
            legacyPackages = import ./default.nix {
              inherit pkgs inputs;
            };
            packages = lib.filterAttrs (_: v: lib.isDerivation v) self'.legacyPackages;
            overlayAttrs.toyvo = self'.legacyPackages;
            devshells.default = {
              # Bun runs the per-package `update.ts` scripts (`bun ./update.ts`).
              packages = [ pkgs.bun ];
              imports = [ "${inputs.devshell}/extra/git/hooks.nix" ];
              git.hooks = {
                enable = true;
                pre-commit.text = self'.legacyPackages.pre-commit.text;
                pre-push.text = self'.legacyPackages.pre-push.text;
              };
            };

            checks =
              let
                pkgChecks = builtins.listToAttrs (
                  builtins.concatMap (
                    { path, drv }:
                    map
                      (
                        o:
                        lib.nameValuePair "${lib.concatStringsSep "-" path}${
                          lib.optionalString (o != "out") "-${o}"
                        }" drv.${o}
                      )
                      (
                        builtins.filter (
                          o:
                          let
                            p = drv.${o};
                          in
                          self.lib.isBuildable p && self.lib.isCacheable p && self.lib.forSystem system p
                        ) drv.outputs
                      )
                  ) (self.lib.flattenPkgsWithPaths self'.packages)
                );
                extraChecks =
                  lib.mapAttrs' (n: lib.nameValuePair "devShells-${n}") (
                    lib.filterAttrs (n: v: self.lib.isCacheable v) self'.devShells
                  )
                  // (deploy-rs-checks.${system} or { });
                allChecks = pkgChecks // extraChecks;
                # Round-robin partition over sorted names so version bombs
                # (e.g. 150 MC-server derivations) spread evenly. Each shard
                # is built by a separate `nix build` in CI, so no single
                # process ever evaluates the whole closure (the OOM killer
                # that took the nas runner at ~19 GB RSS).
                sortedNames = builtins.sort builtins.lessThan (builtins.attrNames allChecks);
                shardNames =
                  k:
                  builtins.concatLists (
                    builtins.genList (
                      i: if i - 4 * builtins.div i 4 == k then [ (builtins.elemAt sortedNames i) ] else [ ]
                    ) (builtins.length sortedNames)
                  );
                mkShard =
                  k:
                  pkgs.runCommand "checks-all-shard-${toString (k + 1)}" {
                    buildInputs = map (n: allChecks.${n}) (shardNames k);
                  } "touch $out";
              in
              allChecks
              // {
                all-shard-1 = mkShard 0;
                all-shard-2 = mkShard 1;
                all-shard-3 = mkShard 2;
                all-shard-4 = mkShard 3;
              };
          };
      }
    );
}
