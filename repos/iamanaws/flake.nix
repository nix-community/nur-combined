{
  description = "iamanaws' nix flake";

  inputs = {
    #### Nixpkgs ####

    # Nixpkgs source, pinned for the entire system
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    llm-agents.url = "github:numtide/llm-agents.nix";

    #### NIXOS ####

    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-mineral.url = "github:nix-community/nix-mineral/v0.5.2-alpha";

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    nix-flatpak.url = "github:gmodena/nix-flatpak";

    #### OPENBSD ####

    nix-openbsd.url = "github:iamanaws/nix-openbsd/openbsd-8.0-r2";
    nixports = {
      url = "github:iamanaws/nixports";
      inputs.nix-openbsd.follows = "nix-openbsd";
    };

    #### DARWIN ####

    nix-darwin = {
      # url = "github:nix-darwin/nix-darwin";
      url = "github:iamanaws/nix-darwin/staging";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };

    #### Home manager ####
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Shameless plug: looking for a way to nixify your themes and make
    # nix-colors.url = "github:misterio77/nix-colors";
    sops-nix.url = "github:Mic92/sops-nix";
  };

  outputs =
    {
      self,
      nixpkgs,
      ...
    }@inputs:
    let
      inherit (self) outputs;

      inherit (nixpkgs) lib;
      hostUtils = import ./lib/hostUtils.nix { inherit lib; };
      hostRegistry = hostUtils.discoverHostRegistry ./os;
      userKeys = hostUtils.collectSshKeys hostRegistry;

      builders = {
        linux = import ./lib/mkNixos.nix { inherit inputs outputs userKeys; };
        openbsd = import ./lib/mkOpenbsd.nix { inherit inputs userKeys; };
        darwin = import ./lib/mkDarwin.nix { inherit inputs outputs; };
      };
      mkHome = import ./lib/mkHome.nix {
        inherit
          hostRegistry
          inputs
          outputs
          nixpkgs
          lib
          ;
      };

      configurationsFor =
        hosts:
        lib.foldl' (
          configurations: host:
          let
            kernel = (lib.systems.elaborate host.device.system).parsed.kernel.name;
            build = builders.${kernel} or (throw "No system builder for ${host.name} (${host.device.system})");
          in
          lib.attrsets.unionOfDisjoint configurations { ${host.name} = build { inherit host; }; }
        ) { } hosts;
      hosts = lib.groupBy (host: if host.hostConfig.isDarwin then "darwin" else "nixos") hostRegistry.all;

      pkgsFor = lib.genAttrs lib.systems.flakeExposed (
        system:
        import nixpkgs {
          inherit system;
          config = import ./lib/nixpkgsConfig.nix { inherit lib; };
        }
      );
      forAllSystems = f: lib.mapAttrs (_: f) pkgsFor;
    in
    {
      formatter = forAllSystems (pkgs: pkgs.nixfmt-tree);
      apps = forAllSystems (pkgs: import ./apps { inherit pkgs inputs; });
      checks = forAllSystems (pkgs: import ./checks { inherit pkgs inputs hostRegistry; });
      packages = forAllSystems (
        pkgs:
        let
          all = import ./pkgs { inherit pkgs; };
        in
        lib.filterAttrs (_: v: lib.isDerivation v && lib.meta.availableOn pkgs.stdenv.hostPlatform v) all
      );
      overlays = import ./overlays {
        inherit lib;
        inherit (inputs) nur;
      };

      # Keep the three-VM test opt-in, outside the regular CI checks.
      legacyPackages = forAllSystems (pkgs: {
        tests.nixos.services.wifi-recovery = pkgs.testers.runNixOSTest {
          imports = [ ./checks/integration/wifi-recovery.nix ];
          _module.args.nixosModules = hostUtils.nixosModules;
          node.specialArgs = { inherit (hostUtils) modules; };
        };
      });

      nixosConfigurations = configurationsFor (hosts.nixos or [ ]);
      darwinConfigurations = configurationsFor (hosts.darwin or [ ]);

      ### Home-Manager standalone configurations ###
      homeConfigurations = mkHome;
    };
}
