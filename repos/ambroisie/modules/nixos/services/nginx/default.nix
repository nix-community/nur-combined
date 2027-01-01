# A simple abstraction layer for almost all of my services' needs
{ config, lib, pkgs, ... }:
let
  cfg = config.my.services.nginx;

  domain = config.networking.domain;
  tinyauthSocket = "/run/tinyauth/tinyauth.sock";

  mkTinyauthAppKey = subdomain:
    lib.toUpper (lib.replaceStrings [ "-" "." "_" ] [ "" "" "" ] subdomain);

  ssoExcludedVHosts = lib.filterAttrs
    (_: v: v.sso.enable && v.sso.excludedPathRegexes != [ ])
    cfg.virtualHosts;

  virtualHostOption = with lib; types.submodule ({ name, ... }: {
    options = {
      subdomain = mkOption {
        type = types.str;
        default = name;
        example = "dev";
        description = ''
          Which subdomain, under config.networking.domain, to use
          for this virtual host.
        '';
      };

      websocketsLocations = mkOption {
        type = with types; listOf str;
        default = [ ];
        example = [ "/socket" ];
        description = ''
          Which locations on this virtual host should be configured for
          websockets.
        '';
      };

      port = mkOption {
        type = with types; nullOr port;
        default = null;
        example = 8080;
        description = ''
          Which port to proxy to, through 127.0.0.1, for this virtual host.
        '';
      };

      redirect = mkOption {
        type = with types; nullOr str;
        default = null;
        example = "https://example.com";
        description = ''
          Which domain to redirect to (301 response), for this virtual host.
        '';
      };

      root = mkOption {
        type = with types; nullOr path;
        default = null;
        example = "/var/www/blog";
        description = ''
          The root folder for this virtual host.
        '';
      };

      socket = mkOption {
        type = with types; nullOr path;
        default = null;
        example = "FIXME";
        description = ''
          The UNIX socket for this virtual host.
        '';
      };

      sso = {
        enable = mkEnableOption "SSO authentication";

        excludedPathRegexes = mkOption {
          type = with types; listOf nonEmptyStr;
          default = [ ];
          example = [ "^/share/\\w+/?$" ];
          description = ''
            Regular expressions matching request paths to exclude from SSO
            authentication. Matched against Tinyauth's cleaned request path
            (trailing slashes and query strings stripped).
          '';
        };
      };

      extraConfig = mkOption {
        type = types.attrs; # FIXME: forward type of virtualHosts
        example = {
          extraConfig = ''
            add_header X-Clacks-Overhead "GNU Terry Pratchett";
          '';

          locations."/".extraConfig = ''
            client_max_body_size 1G;
          '';
        };
        default = { };
        description = ''
          Any extra configuration that should be applied to this virtual host.
        '';
      };
    };
  });
in
{
  options.my.services.nginx = with lib; {
    enable = mkEnableOption "Nginx";

    acme = {
      credentialsFile = mkOption {
        type = types.str;
        example = "/var/lib/acme/creds.env";
        description = ''
          OVH API key file as an 'EnvironmentFile' (see `systemd.exec(5)`)
        '';
      };
    };

    monitoring = {
      enable = my.mkDisableOption "monitoring through grafana and prometheus";
    };

    virtualHosts = mkOption {
      type = types.attrsOf virtualHostOption;
      default = { };
      example = {
        gitea = {
          subdomain = "git";
          port = 8080;
        };
        dev = {
          root = "/var/www/dev";
        };
        jellyfin = {
          port = 8096;
          websocketsLocations = [ "/socket" ];
        };
      };
      description = ''
        List of virtual hosts to set-up using default settings.
      '';
    };

    sso = {
      environmentFile = mkOption {
        type = types.str;
        example = "/var/lib/tinyauth/credentials.env";
        description = ''
          Tinyauth secrets as an 'EnvironmentFile' (see `systemd.exec(5)`).
        '';
      };

      subdomain = mkOption {
        type = types.str;
        default = "tinyauth";
        example = "auth";
        description = "Which subdomain, to use for SSO.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [ ]
      ++ (lib.flip lib.mapAttrsToList cfg.virtualHosts (_: { subdomain, ... } @ args:
      let
        conflicts = [ "port" "root" "socket" "redirect" ];
        optionsNotNull = map (v: args.${v} != null) conflicts;
        optionsSet = lib.filter lib.id optionsNotNull;
      in
      {
        assertion = builtins.length optionsSet == 1;
        message = ''
          Subdomain '${subdomain}' must have exactly one of ${
            lib.concatStringsSep ", " (map (v: "'${v}'") conflicts)
          } configured.
        '';
      }))
      ++ (lib.flip lib.mapAttrsToList cfg.virtualHosts (_: { subdomain, ... } @ args:
      let
        proxyPass = [ "port" "socket" ];
        proxyPassUsed = lib.any (v: args.${v} != null) proxyPass;
      in
      {
        assertion = args.websocketsLocations != [ ] -> proxyPassUsed;
        message = ''
          Subdomain '${subdomain}' can only use 'websocketsLocations' with one of ${
            lib.concatStringsSep ", " (map (v: "'${v}'") proxyPass)
          }.
        '';
      }))
      ++ (lib.flip lib.mapAttrsToList cfg.virtualHosts (_: { subdomain, sso, ... }:
      {
        assertion = sso.excludedPathRegexes != [ ] -> sso.enable;
        message = ''
          Subdomain '${subdomain}' can only use 'sso.excludedPathRegexes' when SSO is enabled.
        '';
      }))
      ++ (
      let
        appKeys = lib.mapAttrsToList
          (_: { subdomain, ... }: mkTinyauthAppKey subdomain)
          ssoExcludedVHosts;
        appKeyCounts = lib.my.countValues appKeys;
        nonUniquesCounts = lib.filterAttrs (_: v: v != 1) appKeyCounts;
        nonUniques = builtins.attrNames nonUniquesCounts;
        mkAssertion = v: {
          assertion = false;
          message = ''
            Tinyauth app key '${v}' cannot appear in multiple virtual hosts.
          '';
        };
      in
      map mkAssertion nonUniques
    )
      ++ (
      let
        ports = lib.my.mapFilter
          (v: v != null)
          ({ port, ... }: port)
          (lib.attrValues cfg.virtualHosts);
        portCounts = lib.my.countValues ports;
        nonUniquesCounts = lib.filterAttrs (_: v: v != 1) portCounts;
        nonUniques = builtins.attrNames nonUniquesCounts;
        mkAssertion = port: {
          assertion = false;
          message = "Port ${port} cannot appear in multiple virtual hosts.";
        };
      in
      map mkAssertion nonUniques
    ) ++ (
      let
        subs = lib.mapAttrsToList (_: { subdomain, ... }: subdomain) cfg.virtualHosts;
        subsCounts = lib.my.countValues subs;
        nonUniquesCounts = lib.filterAttrs (_: v: v != 1) subsCounts;
        nonUniques = builtins.attrNames nonUniquesCounts;
        mkAssertion = v: {
          assertion = false;
          message = ''
            Subdomain '${v}' cannot appear in multiple virtual hosts.
          '';
        };
      in
      map mkAssertion nonUniques
    )
    ;

    services.nginx = {
      enable = true;
      statusPage = true; # For monitoring scraping.

      recommendedBrotliSettings = true;
      recommendedGzipSettings = true;
      recommendedOptimisation = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;

      virtualHosts =
        let
          domain = config.networking.domain;
          mkProxyPass = { websocketsLocations, ... }: proxyPass:
            let
              websockets = lib.genAttrs websocketsLocations (_: {
                inherit proxyPass;
                proxyWebsockets = true;
              });
            in
            { "/" = { inherit proxyPass; }; } // websockets;
          mkVHost = ({ subdomain, ... } @ args: lib.nameValuePair
            "${subdomain}.${domain}"
            (lib.my.recursiveMerge [
              # Base configuration
              {
                forceSSL = true;
                useACMEHost = domain;
              }
              # Proxy to port
              (lib.optionalAttrs (args.port != null) {
                locations = mkProxyPass args "http://127.0.0.1:${toString args.port}";
              })
              # Serve filesystem content
              (lib.optionalAttrs (args.root != null) {
                inherit (args) root;
              })
              # Serve to UNIX socket
              (lib.optionalAttrs (args.socket != null) {
                locations = mkProxyPass args "http://unix:${args.socket}";
              })
              # Redirect to a different domain
              (lib.optionalAttrs (args.redirect != null) {
                locations."/".return = "301 ${args.redirect}$request_uri";
              })
              # VHost specific configuration
              args.extraConfig
              # SSO configuration
              (lib.optionalAttrs args.sso.enable {
                locations."@sso_error".return = "302 $tinyauth_location";

                locations."/" = {
                  extraConfig =
                    # FIXME: check that X-User is dropped otherwise
                    (args.extraConfig.locations."/".extraConfig or "") + ''
                      # Use SSO
                      auth_request /sso-auth;

                      # Redirect to Tinyauth's computed login/unauthorized URL on 401/403
                      auth_request_set $tinyauth_location $upstream_http_x_tinyauth_location;
                      error_page 401 403 = @sso_error;

                      # Set username through header
                      auth_request_set $username $upstream_http_remote_user;
                      proxy_set_header X-User $username;
                    '';
                };

                locations."/sso-auth" = {
                  proxyPass = "http://unix:${tinyauthSocket}:/api/auth/nginx";
                  extraConfig = ''
                    # Do not allow requests from outside
                    internal;

                    # Do not forward the request body
                    proxy_pass_request_body off;
                    proxy_set_header Content-Length "";

                    # Set original URI for matching
                    proxy_set_header X-Forwarded-Uri $request_uri;
                  '';
                };
              })
            ])
          );
        in
        lib.my.genAttrs' (lib.attrValues cfg.virtualHosts) mkVHost;
    };

    services.tinyauth =
      let
        # Escape a value for systemd EnvironmentFile= (see systemd.exec(5)).
        escapeEnvFileValue = v:
          ''"${lib.replaceStrings [ "\\" "\"" ] [ "\\\\" "\\\"" ] v}"'';

        mkAppExcludedSettings = _: { subdomain, sso, ... }:
          let
            appKey = mkTinyauthAppKey subdomain;
            pathAllow =
              if builtins.length sso.excludedPathRegexes == 1 then
                builtins.head sso.excludedPathRegexes
              else
                lib.concatMapStringsSep "|" (p: "(?:${p})") sso.excludedPathRegexes;
          in
          {
            "APPS_${appKey}_CONFIG_DOMAIN" = "${subdomain}.${domain}";
            "APPS_${appKey}_PATH_ALLOW" = escapeEnvFileValue pathAllow;
          };

        appExcludedSettings = lib.concatMapAttrs mkAppExcludedSettings ssoExcludedVHosts;
      in
      {
        enable = true;
        enableUnixSocket = true;

        inherit (cfg.sso) environmentFile;

        settings = {
          APPURL = "https://${cfg.sso.subdomain}.${domain}";
          AUTH_SECURECOOKIE = true;
          AUTH_TRUSTEDPROXIES = "127.0.0.1,::1";
          UI_TITLE = "Ambroisie's SSO";
          # Log auth-related events for fail2ban
          LOG_STREAMS_AUDIT_ENABLED = true;
        } // appExcludedSettings;
      };

    services.fail2ban.jails = {
      tinyauth = {
        settings = {
          port = "http,https";
        };
        filter = {
          Definition = {
            failregex = ''^[^"]* WRN event=login ip=<ADDR> provider=(?:"[^"]*"|\S+) reason=(?:"[^"]*"|\S+) result=failure stream=audit(?:\s|$)'';
            journalmatch = "_SYSTEMD_UNIT=tinyauth.service";
          };
        };
      };
    };

    my.services.nginx.virtualHosts = {
      ${cfg.sso.subdomain} = {
        socket = tinyauthSocket;
      };
    };

    my.services.backup = {
      paths = [
        config.services.tinyauth.dataDir
      ];
    };

    networking.firewall.allowedTCPPorts = [ 80 443 ];

    # Nginx needs to be able to read the certificates and connect to tinyauth's socket
    users.users.nginx.extraGroups = [
      "acme"
      config.services.tinyauth.group
    ];

    security.acme = {
      defaults.email = lib.my.mkMailAddress "bruno.acme" "belanyi.fr";

      acceptTerms = true;
      # Use DNS wildcard certificate
      certs =
        {
          "${domain}" = {
            extraDomainNames = [ "*.${domain}" ];
            dnsProvider = "ovh";
            environmentFile = cfg.acme.credentialsFile;
          };
        };
    };

    systemd.services."acme-order-renew-${domain}" = {
      serviceConfig = {
        Environment = [
          # Since I do a "weird" setup with a wildcard CNAME
          "LEGO_DISABLE_CNAME_SUPPORT=true"
        ];
      };
    };

    services.grafana.provision.dashboards.settings.providers = lib.mkIf cfg.monitoring.enable [
      {
        name = "NGINX";
        options.path = pkgs.nur.repos.alarsyo.grafanaDashboards.nginx;
        disableDeletion = true;
      }
    ];

    services.prometheus = lib.mkIf cfg.monitoring.enable {
      exporters.nginx = {
        enable = true;
        listenAddress = "127.0.0.1";
      };

      scrapeConfigs = [
        {
          job_name = "nginx";
          static_configs = [
            {
              targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.nginx.port}" ];
              labels = {
                instance = config.networking.hostName;
              };
            }
          ];
        }
      ];
    };
  };
}
