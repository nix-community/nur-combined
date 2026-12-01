{
  inputs,
  outputs,
  userKeys,
}:
{
  host,
  extraModules ? [ ],
  specialArgs ? { },
}:
let
  lib = inputs.nixpkgs.lib;
  hostUtils = import ./hostUtils.nix { inherit lib; };

  inherit (host)
    name
    path
    device
    users
    hostConfig
    ;
  homeUsersRoot = inputs.self + "/home/users";
  nixosModules = hostUtils.mkNixosModules (inputs.self + /os/nixos);

  hasHardware = builtins.pathExists (path + "/hardware.nix");
  hasDisko = builtins.pathExists (path + "/disko.nix");

  profileModulePath = import ./profileModule.nix {
    inherit lib name;
    profilesDir = ../os/nixos/profiles;
    inherit (device) profile;
  };

  hmModuleFor =
    user: mode:
    hostUtils.mkHmModulePath {
      inherit homeUsersRoot user;
      backend = "nixos";
      hmModuleMode = mode;
    };

  baseModule =
    { lib, ... }:
    {
      imports = [
        ./nixpkgs.nix
        ./device-options.nix
        ../os/nixos/common
      ];

      inherit device;
      nixpkgs.hostPlatform = lib.mkDefault device.system;

      users.users = lib.mkMerge (
        map (u: {
          ${u.name} = {
            isNormalUser = lib.mkDefault true;
            extraGroups = lib.mkDefault u.groups;
            packages = lib.mkDefault u.packages;
          };
        }) users
      );

      home-manager = {
        backupFileExtension = "bak";
        useUserPackages = lib.mkDefault true;
        useGlobalPkgs = true;
        extraSpecialArgs = {
          inherit inputs outputs;
          flakeRoot = inputs.self;
          inherit hostConfig;
        };
        users = lib.mkMerge (
          map (u: {
            ${u.name}.imports = [ (hmModuleFor u.name u.homeManager.module) ];
          }) (lib.filter (u: u.homeManager.enable) users)
        );
      };
    };

  modules = [
    baseModule
  ]
  ++ lib.optional hasHardware (path + "/hardware.nix")
  ++ lib.optional hasDisko (path + "/disko.nix")
  ++ [
    profileModulePath
    path
  ]
  ++ extraModules;
in
inputs.nixpkgs.lib.nixosSystem {
  inherit modules;
  specialArgs = {
    inherit inputs outputs userKeys;
    flakeRoot = inputs.self;
    nixosRoot = inputs.self + /os/nixos;
    homeRoot = inputs.self + /home;
    inherit homeUsersRoot;
    inherit hostConfig;
    inherit nixosModules;
    inherit (hostUtils) modules;
  }
  // specialArgs;
}
