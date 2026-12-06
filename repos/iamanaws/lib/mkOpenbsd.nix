{ inputs, userKeys }:
{ host }:
let
  hostUtils = import ./hostUtils.nix { inherit (inputs.nixpkgs) lib; };
in
inputs.nix-openbsd.lib.mkNativeSystem {
  specialArgs = {
    inherit userKeys;
    inherit (hostUtils) modules;
    nixports = inputs.nixports.legacyPackages.${host.device.system};
  };
  modules = [
    ./device-options.nix
    host.path
    {
      inherit (host) device;
      networking.hostName = host.device.hostname;
      nixpkgs.hostPlatform = host.device.system;
      system.stateVersion = host.device.stateVersion;
      users.users = builtins.listToAttrs (
        map (user: {
          inherit (user) name;
          value = {
            isNormalUser = true;
            extraGroups = user.groups;
          };
        }) host.users
      );
    }
  ];
}
