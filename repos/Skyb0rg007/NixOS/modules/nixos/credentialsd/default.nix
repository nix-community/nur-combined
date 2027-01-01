{ packagesFor }:
{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.services.credentialsd;

  skyenet = packagesFor pkgs;

  firefoxExtensionId = "credentialsd-helper@iinuwa.xyz";
  nativeMessagingHostName = "xyz.iinuwa.credentialsd_helper";
  nativeMessagingHostFile = "${nativeMessagingHostName}.json";
  chromiumNativeMessagingHost = pkgs.writeText "credentialsd-chromium-native-messaging-host.json" (
    builtins.toJSON {
      name = nativeMessagingHostName;
      description = "Helper for integrating browsers with credentialsd";
      path = "${cfg.package}/bin/credentialsd-firefox-helper";
      type = "stdio";
      allowed_origins = cfg.browserIntegration.chrome.allowedOrigins;
    }
  );
in
{
  options.services.credentialsd = {
    enable = lib.mkEnableOption "credentialsd";

    package = lib.mkPackageOption skyenet "credentialsd" { pkgsText = "skyenet"; };

    portalPackage = lib.mkPackageOption skyenet "xdg-desktop-portal-HEAD" {
      pkgsText = "skyenet";
      extraDescription = ''
        It must provide the experimental Credential portal, which no
        xdg-desktop-portal release has yet. The xdg-desktop-portal service
        runs from this package; xdg-document-portal and
        xdg-permission-store stay on `pkgs.xdg-desktop-portal`.

        When PipeWire is enabled, this package's PipeWire module and
        WirePlumber plugin are loaded too. After 1.22.1 the portal decides
        camera access through them rather than PipeWire's and
        WirePlumber's own portal support, and without them no app sees a
        camera through the camera portal. They are built against
        `pkgs.pipewire` and `pkgs.wireplumber`, so the PipeWire and
        WirePlumber packages in use must match those.
      '';
    };

    browserIntegration = {
      firefox.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Whether to configure the Firefox native messaging host and
          force-install the credentialsd add-on.

          The add-on is unsigned, so it only installs in Firefox builds that
          honor `xpinstall.signatures.required = false`, such as Developer
          Edition and Nightly, in profiles with that preference set.
        '';
      };

      chrome = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to configure Chrome and Chromium native messaging hosts.";
        };

        allowedOrigins = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          example = [ "chrome-extension://abcdefghijklmnopabcdefghijklmnop/" ];
          description = ''
            Chrome extension origins allowed to use the credentialsd native
            messaging host.
          '';
        };
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf config.services.pipewire.enable {
        # The portal's PipeWire module replaces PipeWire's own portal module,
        # which its drop-in disables, and loads only if it is found, so the
        # drop-in and the module path go together. Setting the module path
        # replaces PipeWire's default, so it lists PipeWire's modules too.
        services.pipewire.configPackages = [ cfg.portalPackage ];
        systemd.user.services.pipewire.environment.PIPEWIRE_MODULE_DIR =
          lib.makeSearchPath "lib/pipewire-0.3"
            [
              config.services.pipewire.package
              cfg.portalPackage
            ];
      })
      (lib.mkIf (config.services.pipewire.enable && config.services.pipewire.wireplumber.enable) {
        # The same for WirePlumber, whose drop-in makes the portal's plugin
        # required: WirePlumber doesn't start without it.
        services.pipewire.wireplumber.configPackages = [ cfg.portalPackage ];
        systemd.user.services.wireplumber.environment.WIREPLUMBER_MODULE_DIR =
          lib.makeSearchPath "lib/wireplumber-0.5"
            [
              config.services.pipewire.wireplumber.package
              cfg.portalPackage
            ];
        # The portal marks the PipeWire remotes it hands to apps with
        # `pipewire.access = "xdg-desktop-portal"` and hides every object
        # on them; its plugin then shows the cameras. WirePlumber doesn't
        # know that access, so would give these clients its default
        # permission manager, which shows them everything. This one leaves
        # the portal's permissions alone (default_permissions is
        # PW_PERM_INVALID), as WirePlumber's own portal support did.
        services.pipewire.wireplumber.extraConfig."90-xdg-desktop-portal-access" = {
          "access.permission-managers" = [
            {
              name = "xdg-desktop-portal";
              default_permissions = 4294967295;
            }
          ];
          "access.rules" = [
            {
              matches = [ { "pipewire.access" = "xdg-desktop-portal"; } ];
              actions.update-props.permission_manager_name = "xdg-desktop-portal";
            }
          ];
        };
      })
      {
        environment.systemPackages = [ cfg.package ];

        services.dbus.packages = [ cfg.package ];
        systemd.packages = [ cfg.package ];
        # Has to exist for UiControl's ReadWritePaths
        systemd.user.tmpfiles.rules = [ "d %t/dconf 0700" ];
        systemd.user.services = {
          xdg-desktop-portal = {
            environment.XDG_DESKTOP_PORTAL_ENABLE_EXPERIMENTAL = "Credential";
            serviceConfig.ExecStart = [
              ""
              "${cfg.portalPackage}/libexec/xdg-desktop-portal"
            ];
            # Stops NixOS from replacing the session PATH.
            # GLib uses that PATH to resolve desktop files among other things.
            path = lib.mkForce [ ];
          };
          "xyz.iinuwa.credentialsd.Credentials" = {
            wantedBy = [ "default.target" ];
            path = lib.mkForce [ ];
            serviceConfig = {
              MemoryDenyWriteExecute = true;
              NoNewPrivileges = true;
              ProtectClock = true;
              ProtectControlGroups = true;
              ProtectKernelLogs = true;
              ProtectKernelModules = true;
              ProtectKernelTunables = true;
              RestrictSUIDSGID = true;
              SystemCallArchitectures = "native";
              SystemCallErrorNumber = "EPERM";
              ProtectHostname = true;
              PrivateMounts = true;
              PrivateTmp = true;
              ProtectProc = "invisible";
              ProtectSystem = "strict";
              RestrictNamespaces = true;
              RestrictRealtime = true;
              UMask = "0077";
              ProtectHome = "tmpfs";
              BindReadOnlyPaths = [ "%t/bus" ];
              PrivateIPC = true;
              RestrictAddressFamilies = [
                "AF_UNIX"
                "AF_NETLINK"
                "AF_INET"
                "AF_INET6"
              ];
              SystemCallFilter = [ "@system-service" ];
            };
          };
          "xyz.iinuwa.credentialsd.UiControl" = {
            wantedBy = [ "default.target" ];
            path = lib.mkForce [ ];
            serviceConfig = {
              MemoryDenyWriteExecute = false; # for dconf (?)
              NoNewPrivileges = true;
              ProtectClock = true;
              ProtectControlGroups = true;
              ProtectKernelLogs = true;
              ProtectKernelModules = true;
              ProtectKernelTunables = true;
              RestrictSUIDSGID = true;
              SystemCallArchitectures = "native";
              SystemCallErrorNumber = "EPERM";
              ProtectHostname = true;
              PrivateMounts = true;
              PrivateTmp = true;
              ProtectProc = "invisible";
              ProtectSystem = "strict";
              RestrictNamespaces = true;
              RestrictRealtime = true;
              UMask = "0077";
              ProtectHome = "read-only";
              ReadWritePaths = [ "%t/dconf" ];
              PrivateIPC = true;
              PrivateNetwork = true;
              RestrictAddressFamilies = [
                "AF_UNIX"
                "AF_NETLINK"
              ];
              SystemCallFilter = [ "@system-service" ];
            };
          };
        };

        xdg.portal = {
          enable = true;
          extraPortals = [ cfg.package ];
          config.common."org.freedesktop.impl.portal.experimental.Credential" = "credentialsd";
        };

        programs.firefox = lib.mkIf cfg.browserIntegration.firefox.enable {
          nativeMessagingHosts.packages = [ cfg.package ];
          policies.ExtensionSettings.${firefoxExtensionId} = {
            installation_mode = "force_installed";
            install_url = "file://${cfg.package}/share/credentialsd/credentialsd-firefox-helper.xpi";
          };
        };

        environment.etc =
          lib.mkIf
            (cfg.browserIntegration.chrome.enable && cfg.browserIntegration.chrome.allowedOrigins != [ ])
            {
              "chromium/native-messaging-hosts/${nativeMessagingHostFile}".source = chromiumNativeMessagingHost;
              "opt/chrome/native-messaging-hosts/${nativeMessagingHostFile}".source = chromiumNativeMessagingHost;
            };

        warnings =
          lib.optional
            (cfg.browserIntegration.chrome.enable && cfg.browserIntegration.chrome.allowedOrigins == [ ])
            ''
              services.credentialsd.browserIntegration.chrome.enable is true, but
              services.credentialsd.browserIntegration.chrome.allowedOrigins is empty.
              Chrome and Chromium require explicit extension origins for native messaging.
            '';
      }
    ]
  );
}
