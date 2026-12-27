{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager.url = "github:nix-community/home-manager/master";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    nur.url = "github:nix-community/NUR";
    nur.inputs.nixpkgs.follows = "nixpkgs";

    darkmatter-grub-theme.url = "gitlab:VandalByte/darkmatter-grub-theme";
    darkmatter-grub-theme.inputs.nixpkgs.follows = "nixpkgs";

    nix-index-database.url = "github:Mic92/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    niri = {
      url = "github:sodiboo/niri-flake";
    };

    bluetooth-player = {
      url = "github:slaier/bluetooth-player";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agents-nix.url = "github:sudosubin/agents.nix";
    agents-nix.inputs.nixpkgs.follows = "nixpkgs";

    audio-cpp.url = "github:0xShug0/audio.cpp";
    audio-cpp.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";
      hostname = "local";

      lib = nixpkgs.lib;
      mylib = import ./lib { inherit lib; };
      overlayList =
        mylib.recursiveValuesToList (
          mylib.fromDirectoryRecursive {
            directory = ./modules;
            filename = "overlay.nix";
            transformer = import;
          }
        )
        ++ mylib.recursiveValuesToList packageOverlays;
      pkgs = import nixpkgs {
        inherit system;
        overlays = overlayList;
        config = {
          allowUnfree = true;
        };
      };

      nixosModules = mylib.fromDirectoryRecursive {
        directory = ./modules;
        filename = "default.nix";
        transformer = lib.id;
      };
      homeModules = mylib.fromDirectoryRecursive {
        directory = ./modules;
        filename = "home.nix";
        transformer = lib.id;
      };
      packages = mylib.fromDirectoryRecursive {
        directory = ./modules;
        filename = "package.nix";
        transformer = pkg: pkgs.callPackage pkg { };
      };
      packageOverlays = mylib.fromDirectoryRecursive {
        directory = ./modules;
        filename = "package.nix";
        transformer =
          pkg:
          let
            name = builtins.baseNameOf (builtins.dirOf pkg);
          in
          final: prev:
          assert !(lib.hasAttr name prev);
          {
            "${name}" = final.callPackage pkg { };
          };
      };
    in
    {
      overlays.default = lib.composeManyExtensions overlayList;
      packages.${system} = mylib.flattenAttrset packages;
      formatter.${system} = pkgs.nixfmt-tree;
      nixosConfigurations.${hostname} = lib.nixosSystem {
        modules = with inputs; [
          darkmatter-grub-theme.nixosModule
          home-manager.nixosModules.home-manager
          niri.nixosModules.niri
          nix-index-database.nixosModules.nix-index
          nur.modules.nixos.default
          sops-nix.nixosModules.sops
          (
            { config, lib, ... }:
            {
              _module.args = {
                inherit inputs;
              };
              imports = (mylib.recursiveValuesToList nixosModules) ++ [
                ./hosts/local
              ];

              nixpkgs.overlays = overlayList ++ [
                bluetooth-player.overlays."${config.nixpkgs.hostPlatform.system}".default
                niri.overlays.niri
                agents-nix.overlays.default
                (final: prev: {
                  audio-cpp-vulkan = audio-cpp.packages."${config.nixpkgs.hostPlatform.system}".vulkan;
                })
              ];

              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                sharedModules = [
                  sops-nix.homeManagerModules.sops
                  nix-index-database.homeModules.nix-index
                ];
                users.nixos.imports = mylib.recursiveValuesToList homeModules;
              };

              networking.hostName = lib.mkDefault hostname;
            }
          )
        ];
      };
      nixosConfigurations."installer" = lib.nixosSystem {
        inherit system;
        modules = [
          ./hosts/installer
        ];
      };
      devShells.${system}.default =
        with pkgs;
        mkShell {
          packages = [
            just
            nix-update
            nixos-rebuild
            nodejs
            sops
          ];
        };
    };
}
