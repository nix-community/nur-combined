{
  config,
  lib,
  vaculib,
  pkgs,
  ...
}:
let
  socketDir = "/run/matrix-unix-socket";
  socketPath = "${socketDir}/socket.unix";
  delegatedName = "matrix.shelvacu.com";
  wellKnownServer = builtins.toJSON { "m.server" = "${delegatedName}"; };
  wellKnownClient = builtins.toJSON {
    "m.homeserver".base_url = "https://${delegatedName}";
    # MatrixRTC / Element Call focus. Backend configured in ./matrix-rtc.nix.
    "org.matrix.msc4143.rtc_foci" = [
      {
        type = "livekit";
        livekit_service_url = "https://matrix-rtc.shelvacu.com";
      }
    ];
  };
in
{
  systemd.tmpfiles.settings.whatever.${socketDir}.d = {
    user = config.services.matrix-continuwuity.user;
    group = "caddy";
    mode = vaculib.accessModeStr {
      user = "all";
      group = {
        read = true;
        execute = true;
      };
    };
  };
  services.matrix-continuwuity = {
    enable = true;
    package = pkgs.matrix-continuwuity_latest;
    settings.global = {
      unix_socket_path = socketPath;
      unix_socket_perms = 666; # this is so cursed
      # unix_socket_perms = vaculib.accessModeStr { all.read = true; all.write = true; };
      server_name = "sv.mt";
      allow_federation = true;
      allow_announcements_check = false;
      new_user_displayname_suffix = "";
      ip_lookup_strategy = 5;
      log_colors = false;
      federation_timeout = 15;
    };
  };

  services.caddy.virtualHosts = {
    "matrix.shelvacu.com" = {
      vacu.hsts = "preload";
      serverAliases = [ "matrix.shelvacu.com:8448" ];
      extraConfig = ''
        reverse_proxy unix/${socketPath}
      '';
    };
    "sv.mt".extraConfig = lib.mkBefore ''
      handle /.well-known/matrix/server {
        header Content-Type application/json
        respond `${wellKnownServer}` 200
      }
      handle /.well-known/matrix/client {
        header Content-Type application/json
        header Access-Control-Allow-Origin *
        respond `${wellKnownClient}` 200
      }
    '';
  };

  networking.firewall.allowedTCPPorts = [ 8448 ];
}
