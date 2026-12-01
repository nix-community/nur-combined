{
  lib,
  pkgs,
  modules,
  userKeys,
  ...
}:
{
  imports = [
    ./hardware.nix
    modules.ssh.client
    modules.ssh.server
  ];
  console.keyMap = "la";

  services.resolvd.enable = true;
  services.openssh.settings.AllowUsers = [ "iamanaws" ];

  users.users = {
    iamanaws.openssh.authorizedKeys.keys = [ userKeys.archimedes.iamanaws ];
    fish.description = "Resident package tester";

    root.initialHashedPassword = lib.mkForce "*";
    root.hashedPasswordFile = builtins.toFile "locked-password" "*\n";
  };

  security.doas.extraRules = [
    {
      users = [ "iamanaws" ];
      setEnv = [ "-SSH_AUTH_SOCK" ];
    }
  ];

  environment.systemPackages = [
    pkgs.hello
    pkgs.jq
  ]
  ++ (with pkgs.openbsd; [
    hexdump
    kbd
    whereis
  ]);
}
