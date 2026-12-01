{
  lib,
  pkgs,
  userKeys,
  ...
}:
{
  imports = [ ./hardware.nix ];
  console.keyMap = "la";

  services.resolvd.enable = true;
  services.openssh.settings = {
    AllowUsers = [ "iamanaws" ];
    PermitRootLogin = "no";
    PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
  };

  users.users = {
    iamanaws.openssh.authorizedKeys.keys = [ userKeys.archimedes.iamanaws ];
    fish.description = "Resident package tester";

    # bestie inherits this initial value. Existing bestie passwords survive activation.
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
