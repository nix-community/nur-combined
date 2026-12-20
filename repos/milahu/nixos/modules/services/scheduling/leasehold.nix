{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.leasehold;
in
{
  options.services.leasehold = {
    enable = lib.mkEnableOption "the system-wide Leasehold scheduler";

    group = lib.mkOption {
      type = lib.types.str;
      default = "users";
      description = "Group to run Leasehold as. Members can connect to the daemon socket.";
    };

    package = lib.mkOption {
      type = lib.types.package;

      default = pkgs.python3Packages.callPackage ../../../../pkgs/development/python-modules/leasehold { };
      # defaultText = lib.literalExpression "pkgs.python3Packages.callPackage ../../../../pkgs/development/python-modules/leasehold { }";

      # default = pkgs.nur.repos.milahu.leasehold;
      defaultText = lib.literalExpression "pkgs.nur.repos.milahu.leasehold";

      # TODO add leasehold to nixpkgs
      # default = pkgs.leasehold;
      # defaultText = lib.literalExpression "pkgs.leasehold";

      description = "Leasehold package to use for the daemon and CLI.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    users.groups.${cfg.group} = { };
    users.users.leasehold = {
      isSystemUser = true;
      group = cfg.group;
    };

    systemd.services.leasehold = {
      description = "Leasehold system scheduler";
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        ExecStart = "${lib.getExe cfg.package} serve --system";
        User = "leasehold";
        Group = cfg.group;
        RuntimeDirectory = "leasehold";
        RuntimeDirectoryMode = "0750";
        StateDirectory = "leasehold";
        StateDirectoryMode = "0700";
        UMask = "0077";
        Restart = "on-failure";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
      };
    };
  };
}
