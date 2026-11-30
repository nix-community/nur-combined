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
    # Keep the USB's login until iamanaws has been tested on hardware.
    AllowUsers = [
      "iamanaws"
      "bestie"
    ];
    PermitRootLogin = "no";
    # PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
  };

  users.users = {
    iamanaws.openssh.authorizedKeys.keys = [ userKeys.archimedes.iamanaws ];
    fish.description = "Resident package tester";

    # bestie inherits this initial value. Existing bestie passwords survive activation.
    root.initialHashedPassword = lib.mkForce "*";
    root.hashedPasswordFile = "${pkgs.writeText "locked-password" "*\n"}";
  };

  security.doas.extraRules = [
    {
      users = [ "iamanaws" ];
      noPass = true;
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
