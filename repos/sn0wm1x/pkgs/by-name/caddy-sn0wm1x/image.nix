# Container image for caddy-sn0wm1x, modelled after caddyserver/caddy-docker.
{
  lib,
  dockerTools,
  caddy-sn0wm1x,
  busybox,
  mailcap,
  tzdata,
  tag ? "latest",
}:
let
  caddy = lib.getExe caddy-sn0wm1x;
in
dockerTools.buildLayeredImage {
  name = "ghcr.io/sn0wm1x/caddy-sn0wm1x";
  inherit tag;

  contents = [
    caddy-sn0wm1x
    # Shell and basic tools for troubleshooting with `docker exec <ctr> sh`.
    # About 1 MiB; the alpine-based upstream image ships BusyBox too.
    busybox
    # ACME, dns.providers.cloudflare and dynamic_dns need system trust roots.
    dockerTools.caCertificates
    # Provides /etc/passwd, /etc/group and /etc/nsswitch.conf for non-root runs.
    dockerTools.fakeNss
    # Provides /etc/mime.types for webdav and file_server.
    mailcap
    # Provides /share/zoneinfo for log time zones (ZONEINFO below).
    tzdata
  ];

  extraCommands = ''
    mkdir -p config/caddy data/caddy etc/caddy srv tmp usr/share/caddy
    chmod 1777 tmp
    install -m 644 ${./Caddyfile} etc/caddy/Caddyfile
  '';

  config = {
    Entrypoint = [ caddy ];
    Cmd = [
      "run"
      "--config"
      "/etc/caddy/Caddyfile"
      "--adapter"
      "caddyfile"
    ];
    WorkingDir = "/srv";
    Env = [
      "XDG_CONFIG_HOME=/config"
      "XDG_DATA_HOME=/data"
      "ZONEINFO=/share/zoneinfo"
      # Lets `docker run <image> docker-proxy` extend the bundled Caddyfile
      # with sites discovered from Docker labels.
      "CADDY_DOCKER_CADDYFILE_PATH=/etc/caddy/Caddyfile"
    ];
    ExposedPorts = {
      "80/tcp" = { };
      "443/tcp" = { };
      "443/udp" = { };
      "2019/tcp" = { };
    };
    Volumes = {
      "/config" = { };
      "/data" = { };
    };
    Labels = {
      "org.opencontainers.image.title" = "caddy-sn0wm1x";
      "org.opencontainers.image.description" = "Caddy with plugins selected by SN0WM1X";
      "org.opencontainers.image.source" = "https://github.com/sn0wm1x/ur";
      "org.opencontainers.image.licenses" = "Apache-2.0";
      "org.opencontainers.image.version" = caddy-sn0wm1x.version;
    };
  };

  meta = {
    description = "Container image of caddy-sn0wm1x";
    homepage = "https://github.com/sn0wm1x/ur";
    license = caddy-sn0wm1x.meta.license;
    maintainers = caddy-sn0wm1x.meta.maintainers;
    platforms = lib.platforms.linux;
  };
}
