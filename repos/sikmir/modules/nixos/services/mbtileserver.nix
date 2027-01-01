{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.services.mbtileserver;
  description = "MBTiles server";
in
{
  options.services.mbtileserver = {
    enable = mkEnableOption description;
    package = mkPackageOption pkgs "mbtileserver" { };
    address = mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = "IP address to listen on.";
    };
    port = mkOption {
      type = types.port;
      default = 8000;
      description = "Server port.";
    };
    tileDir = mkOption {
      type = types.path;
      default = "/srv/tilesets";
      description = "The path where *.mbtiles files stored.";
    };
    tilesOnly = mkOption {
      type = types.bool;
      default = true;
      description = "Only enable tile endpoints.";
    };
    nginx = mkOption {
      default = { };
      description = ''
        Configuration for nginx reverse proxy.
      '';
      type = types.submodule {
        options = {
          enable = mkOption {
            type = types.bool;
            default = false;
            description = ''
              Configure the nginx reverse proxy settings.
            '';
          };
          hostName = mkOption {
            type = types.str;
            description = ''
              The hostname use to setup the virtualhost configuration
            '';
          };
        };
      };
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      systemd.services.mbtileserver = {
        inherit description;
        after = [ "network.target" ];
        wantedBy = [ "multi-user.target" ];
        environment.TILE_DIR = cfg.tileDir;
        serviceConfig = {
          DynamicUser = true;
          LogsDirectory = "mbtileserver";
          ExecStart = "${getExe cfg.package} --enable-fs-watch ${lib.optionalString cfg.tilesOnly "--tiles-only"} --host ${cfg.address} --port ${toString cfg.port}";
          Restart = "always";
        };
      };
    }
    (mkIf cfg.nginx.enable {
      services.nginx = {
        enable = true;
        virtualHosts."${cfg.nginx.hostName}" = {
          locations."/" = {
            root = cfg.tileDir;
            extraConfig = ''
              autoindex on;
              autoindex_exact_size off;
            '';
          };
          locations."/services" = {
            proxyPass = "http://${cfg.address}:${toString cfg.port}";
            extraConfig = ''
              #proxy_set_header Host ''$host;
              #proxy_set_header X-Forwarded-Host ''$server_name;
              #proxy_set_header X-Real-IP ''$remote_addr;
              more_set_headers -s '200 201 204 206 301 302 303 304 307 308' 'Cache-Control: public, max-age=3600, must-revalidate';
            '';
          };
        };
      };
    })
  ]);
}
