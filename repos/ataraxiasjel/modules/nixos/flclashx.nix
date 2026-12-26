{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.flclashx;

  # NixOS assigns unpinned UIDs/GIDs during activation, so resolve the owner
  # when the unit starts instead of baking IDs in at build time.
  ownerGroup = (config.users.users.${cfg.user} or { }).group or cfg.user;

  launch = pkgs.writeShellScript "flclashx-helper" ''
    FLCLASH_HELPER_OWNER_UID=$(${lib.getExe' pkgs.coreutils "id"} -u ${lib.escapeShellArg cfg.user})
    FLCLASH_HELPER_OWNER_GID=$(${lib.getExe' pkgs.coreutils "id"} -g ${lib.escapeShellArg cfg.user})
    export FLCLASH_HELPER_OWNER_UID FLCLASH_HELPER_OWNER_GID
    exec ${lib.escapeShellArg "${cfg.package}/app/flclashx/FlClashXHelperService"}
  '';
in
{
  options.services.flclashx = {
    enable = lib.mkEnableOption "the FlClashX Helper, which runs the FlClash Core as root";

    package = lib.mkPackageOption pkgs "flclashx" { };

    user = lib.mkOption {
      type = lib.types.str;
      example = "alice";
      description = ''
        The existing NixOS account allowed to drive the FlClashX Helper and
        whose TUN traffic the Core carries. The Helper socket is a 0660 Unix
        socket owned by root with this account's primary group, and connections
        from any other UID are dropped.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.users.users ? ${cfg.user};
        message = "services.flclashx.user names ${cfg.user}, which no users.users entry defines.";
      }
      {
        assertion = cfg.user != "root";
        message = "services.flclashx.user cannot be root: the Helper rejects UID 0.";
      }
    ];

    environment.systemPackages = [ cfg.package ];

    systemd.services.flclashx-helper = {
      description = "FlClashX Helper starts the FlClash Core with the privileges TUN mode needs.";

      after = [
        "network-online.target"
        "nftables.service"
        "iptables.service"
      ];
      wants = [ "network-online.target" ];
      startLimitIntervalSec = 60;
      startLimitBurst = 5;

      wantedBy = [ "multi-user.target" ];

      # The Core shells out to iptables and nft to redirect traffic.
      path = with pkgs; [
        iproute2
        iptables
        nftables
      ];

      serviceConfig = {
        Type = "simple";
        ExecStart = launch;
        User = "root";
        Group = ownerGroup;
        Restart = "on-failure";
        RestartSec = 5;

        # The Core talks to the app through /tmp/FlClashSocket_*.sock, so a
        # private /tmp would break it.
        RuntimeDirectory = "flclashx";
        RuntimeDirectoryMode = "0755";
      };
    };
  };
}
