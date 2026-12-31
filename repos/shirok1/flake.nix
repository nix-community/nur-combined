{
  description = "My personal NUR repository";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    daeuniverse.url = "github:daeuniverse/flake.nix";
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/*";
    llm-agents.url = "github:numtide/llm-agents.nix";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    catppuccin.url = "github:catppuccin/nix";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    rules.url = "github:shirok1/rules.nix";
    rules.inputs.nixpkgs.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    microvm.url = "github:microvm-nix/microvm.nix";
    microvm.inputs.nixpkgs.follows = "nixpkgs";
  };
  outputs =
    {
      self,
      nixpkgs,
      daeuniverse,
      determinate,
      llm-agents,
      home-manager,
      catppuccin,
      sops-nix,
      rules,
      flake-parts,
      microvm,
    }@inputs:
    # https://flake.parts/module-arguments.html
    flake-parts.lib.mkFlake { inherit inputs; } (
      top@{
        config,
        withSystem,
        moduleWithSystem,
        ...
      }:
      {
        imports = [
          # Optional: use external flake logic, e.g.
          inputs.flake-parts.flakeModules.easyOverlay
        ];
        flake =
          # Put your original flake attributes here.
          let
            inherit (inputs.flake-parts.lib) importApply;
            fexAutoPatchelfOverlay = final: prev: {
              auto-patchelf = prev.auto-patchelf.overrideAttrs (old: {
                nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ final.makeWrapper ];
                postFixup = (old.postFixup or "") + ''
                  wrapProgram "$out/bin/auto-patchelf" \
                    --prefix PYTHONPATH : \
                    "${final.python3Packages.pyelftools}/${final.python3.sitePackages}"
                '';
              });
            };
            pkgs64 = import nixpkgs {
              system = "x86_64-linux";
              config.allowUnfree = true;
              overlays = [ fexAutoPatchelfOverlay ];
            };
            pkgsOverlays = {
              nixpkgs.overlays = [
                self.overlays.default
                (final: prev: {
                  x86_64 = pkgs64;
                  shirok1-x86_64 = import ./default.nix { pkgs = pkgs64; };
                })
                (final: _prev: {
                  llm-agents = inputs.llm-agents.packages.${final.stdenv.hostPlatform.system};
                })
                inputs.rules.overlays.default
              ];
            };
          in
          {
            nixosModules = import ./modules {
              inherit importApply withSystem;
              localFlake = self;
            };

            nixosConfigurations =
              let
                mkSystem =
                  machine: extraModules:
                  nixpkgs.lib.nixosSystem {
                    specialArgs = { inherit inputs; };
                    modules = [
                      pkgsOverlays

                      (./. + "/nixos/machines/${machine}/configuration.nix")

                      determinate.nixosModules.default

                      home-manager.nixosModules.home-manager
                      {
                        home-manager.useGlobalPkgs = true;
                        home-manager.useUserPackages = true;
                        home-manager.users.shiroki = {
                          imports = [
                            ./home.nix
                            catppuccin.homeModules.catppuccin
                          ];
                        };

                        # Optionally, use home-manager.extraSpecialArgs to pass
                        # arguments to home.nix
                        home-manager.extraSpecialArgs = {
                          inherit machine;
                        };
                      }

                      inputs.daeuniverse.nixosModules.daed

                      catppuccin.nixosModules.catppuccin
                      {
                        catppuccin.autoEnable = true;
                        catppuccin.cache.enable = true;
                      }
                    ]
                    ++ extraModules;
                  };
              in
              {
                leigod = nixpkgs.lib.nixosSystem {
                  system = "aarch64-linux";
                  modules = [
                    inputs.microvm.nixosModules.microvm
                    ./nixos/machines/leigod/configuration.nix
                  ];
                };

                nixo6n = mkSystem "o6n" [
                  sops-nix.nixosModules.sops
                  {
                    sops = {
                      environment = {
                        SOPS_AGE_SSH_PRIVATE_KEY_FILE = "/etc/ssh/ssh_host_ed25519_key";
                      };
                    };
                  }
                  self.nixosModules.cix-npu-driver
                  self.nixosModules.edk2-cix
                  self.nixosModules.osmo-fl2k
                  self.nixosModules.peerbanhelper
                  self.nixosModules.qbittorrent-clientblocker
                  self.nixosModules.snell-server
                ];

                nixopi5 = mkSystem "opi5" [
                  sops-nix.nixosModules.sops
                  {
                    sops = {
                      environment = {
                        SOPS_AGE_SSH_PRIVATE_KEY_FILE = "/etc/ssh/ssh_host_ed25519_key";
                      };
                    };
                  }
                  self.nixosModules.msd-lite
                  self.nixosModules.qbittorrent-clientblocker
                  self.nixosModules.snell-server
                ];
              };
          };
        systems =
          # systems for which you want to build the `perSystem` attributes
          nixpkgs.lib.systems.flakeExposed;
        perSystem =
          {
            config,
            pkgs,
            system,
            ...
          }:
          {
            _module.args.pkgs = import self.inputs.nixpkgs {
              inherit system;
              config.allowUnfree = true;
            };

            overlayAttrs.shirok1 = config.packages;

            packages =
              let
                regularPackages = pkgs.lib.filesystem.packagesFromDirectoryRecursive {
                  callPackage = pkgs.lib.callPackageWith (pkgs // regularPackages);
                  directory = ./pkgs;
                };
                kmodPackages =
                  if pkgs.stdenv.hostPlatform.isLinux then
                    let
                      mkPackages =
                        suffix: kernelPackages:
                        with pkgs.lib;
                        mapAttrs' (name: nameValuePair "${name}_${suffix}") (
                          filesystem.packagesFromDirectoryRecursive {
                            callPackage = kernelPackages.callPackage;
                            directory = ./_pkgs;
                          }
                        );
                    in
                    pkgs.lib.mergeAttrsList [
                      (mkPackages "latest" pkgs.linuxPackages_latest)
                      (mkPackages "lts" pkgs.linuxPackages)
                    ]
                  else
                    { };
              in
              regularPackages // kmodPackages;
          };
      }
    );
}
