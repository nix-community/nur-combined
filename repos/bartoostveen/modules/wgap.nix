{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    # keep-sorted start
    all
    any
    escapeShellArg
    filter
    filterAttrsRecursive
    findFirst
    foldl'
    getExe
    mkBefore
    mkDefault
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optional
    types
    # keep-sorted end
    ;

  inherit (types)
    # keep-sorted start
    attrs
    attrsOf
    bool
    either
    enum
    ints
    listOf
    nullOr
    path
    str
    submodule
    # keep-sorted end
    ;

  cfg = config.services.wgap;

  configFormat = pkgs.formats.toml { };

  dedupePeers = foldl' (
    acc: peer:
    if any (existing: existing.wg_pubkey == peer.wg_pubkey) acc then
      map (existing: if existing.wg_pubkey == peer.wg_pubkey then peer else existing) acc
    else
      acc ++ [ peer ]
  ) [ ];

  mkPeersType =
    elemType:
    let
      base = listOf elemType;
    in
    base
    // {
      merge = loc: defs: dedupePeers (base.merge loc defs);
      substSubModules = m: mkPeersType (elemType.substSubModules m);
    };

  port = 51821;
  runtimeDir = "/run/wgap";
  runtimeConfig = "${runtimeDir}/config.toml";

  hostWireguardInterface =
    if cfg.host.enable then
      config.networking.wireguard.interfaces.${cfg.settings.local.interface} or null
    else
      null;
  hostWireguardPeers = if hostWireguardInterface == null then [ ] else hostWireguardInterface.peers;

  derivedHostPeers =
    if cfg.host.enable then
      map (peer: {
        wg_pubkey = peer.publicKey;
        peering_pubkey = cfg.extraPeeringPubkeys.${peer.publicKey};
        allowed_ips = peer.allowedIPs;
        fallback =
          if cfg.host.fallback != null then
            cfg.host.fallback
          else if peer.endpoint != null then
            peer.endpoint
          else
            "keep";
      }) (filter (peer: cfg.extraPeeringPubkeys ? ${peer.publicKey}) hostWireguardPeers)
    else
      [ ];

  hostWireguardUnits = optional (
    cfg.host.enable && !config.networking.wireguard.useNetworkd
  ) "wireguard-${cfg.settings.local.interface}.service";

  mergeConfigScript = pkgs.writeShellApplication {
    name = "wgap-merge-config";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.yq-go
    ];
    text = ''
      umask 0077

      tmp="$(mktemp ${escapeShellArg "${runtimeDir}/.config.toml.XXXXXX"})"
      trap 'rm -f "$tmp"' EXIT
      ${
        if cfg.secretsFile == null then
          "install -m 0600 ${escapeShellArg (toString cfg.configFile)} \"$tmp\""
        else
          "yq eval-all --input-format toml --output-format toml \". as \\$item ireduce ({}; . * \\$item)\" ${escapeShellArg (toString cfg.configFile)} ${escapeShellArg (toString cfg.secretsFile)} > \"$tmp\""
      }
      chmod 0600 "$tmp"
      mv -f "$tmp" ${escapeShellArg runtimeConfig}
      trap - EXIT
    '';
  };
in
{
  options.services.wgap = {
    enable = mkEnableOption "wgap, a daemon to automatically peer with preconfigured WireGuard peers";
    package = mkPackageOption pkgs "wgap" { };
    openFirewall = mkOption {
      description = "Whether to open UDP port ${toString port} in the firewall for wgap's multicast discovery";
      type = bool;
      default = true;
    };
    configFile = mkOption {
      description = "File that contains the server config, overrides {option}`services.wgap.settings`!";
      type = path;
      default = configFormat.generate "wgap.toml" (
        filterAttrsRecursive (_: value: value != null) cfg.settings
      );
      defaultText = "<<generated TOML from services.wgap.settings>>";
    };
    environmentFile = mkOption {
      description = ''
        File that contains environment variables for wgap.

        ::: {.note}
        wgap does not read its configuration from environment variables, so this cannot be used to pass secrets.
        Use {option}`services.wgap.secretsFile` instead.
        :::
      '';
      type = nullOr path;
      default = null;
      example = "/run/secrets/wgap.env";
    };
    secretsFile = mkOption {
      description = ''
        File that contains secret wgap config as a TOML fragment.
        It is merged over {option}`services.wgap.configFile` at runtime, as part of prestart and reload,
        with values from this file taking precedence.
        Arrays (such as `peers`) are replaced, not merged.

        An example file for the peering private key:

        ```toml
        [local]
        peering_privkey = "..."
        ```
      '';
      type = nullOr path;
      default = null;
      example = "/run/secrets/wgap.toml";
    };
    host = {
      enable = mkOption {
        description = ''
          Whether to use {option}`networking.wireguard.interfaces` as a source of wgap peers.

          When enabled, {option}`services.wgap.settings.local.interface` selects the WireGuard interface.
          Peers of that interface whose public key is in {option}`services.wgap.extraPeeringPubkeys`
          are appended to {option}`services.wgap.settings.peers` unless already listed there.

          Every peer in {option}`services.wgap.settings.peers` must have a `wg_pubkey` matching a peer
          of that interface. When `allowed_ips` is omitted, it is taken from the matching WireGuard peer.
          When `peering_pubkey` is omitted, it is looked up in {option}`services.wgap.extraPeeringPubkeys`.

          The peering key must be an Ed25519 key and cannot be derived from the WireGuard X25519 public key.
        '';
        type = bool;
        default = true;
        example = false;
      };
      fallback = mkOption {
        description = ''
          The default fallback policy for the host's WireGuard peers.

          May either be keep, remove, or the fallback endpoint to restore to.
          Set to null to fall back to the original endpoint.
        '';
        type = nullOr (
          either str (enum [
            "keep"
            "remove"
          ])
        );
        default = "keep";
        example = null;
      };
    };
    extraPeeringPubkeys = mkOption {
      description = ''
        Mapping of WireGuard public key to wgap Ed25519 peering public key.

        Used when a peer in {option}`services.wgap.settings.peers` omits `peering_pubkey`, and when
        {option}`services.wgap.host.enable` is enabled to select and append peers from
        {option}`networking.wireguard.interfaces`.
      '';
      type = attrsOf str;
      default = { };
      example = {
        "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=" = "eGFtcGxlIHBlZXJpbmcgcHVibGljIGtleQ==";
      };
    };
    settings = mkOption {
      description = ''
        wgap server config

        ::: {.warning}
        These settings will be world-readable, do not use for secrets!
        Instead, specify a secret config fragment in {option}`services.wgap.secretsFile`.
        :::
      '';
      type = submodule {
        freeformType = attrs;
        options = {
          local = {
            interface = mkOption {
              description = "WireGuard interface to manage";
              type = str;
              example = "wg0";
            };
            peering_privkey = mkOption {
              description = ''
                Ed25519 private key used to authenticate peering discovery packets

                ::: {.warning}
                This key will be world-readable! Never use this in production!
                Instead, specify it in {option}`services.wgap.secretsFile`.
                :::
              '';
              type = nullOr str;
              default = null;
              example = "base64-encoded-private-key";
            };
            bind = mkOption {
              description = "IPv4 address to bind multicast discovery to, all LAN interfaces when unset";
              type = nullOr str;
              default = null;
              example = "192.168.1.10";
            };
            discovery_interval = mkOption {
              description = "Seconds between discovery packets";
              type = ints.positive;
              default = 10;
              example = 5;
            };
            peer_timeout = mkOption {
              description = "Seconds before a peer without a WireGuard handshake loses its LAN endpoint; must be at least 180 + 2 * discovery_interval";
              type = ints.positive;
              default = 200;
              example = 300;
            };
            allowed_interfaces = mkOption {
              description = "Network interfaces to send and receive discovery packets on, all non-WireGuard LAN interfaces when empty";
              type = listOf str;
              default = [ ];
              example = [
                "eth0"
              ];
            };
          };
          peers = mkOption {
            description = ''
              Peers that wgap may discover and update.

              With {option}`services.wgap.host.enable` enabled, every `wg_pubkey` must match a peer
              of the selected host WireGuard interface. `allowed_ips` may be omitted and is then taken
              from that host peer.

              `peering_pubkey` may be omitted when the peer's `wg_pubkey` is mapped in
              {option}`services.wgap.extraPeeringPubkeys`. It is an Ed25519 public key and cannot
              be derived from the WireGuard X25519 public key.
            '';
            type = mkPeersType (
              submodule (
                { config, ... }:
                {
                  options = {
                    peering_pubkey = mkOption {
                      description = "Ed25519 public key of the peer; when unset, looked up in services.wgap.extraPeeringPubkeys using wg_pubkey";
                      type = nullOr str;
                      default = null;
                      example = "base64-encoded-public-key";
                    };
                    wg_pubkey = mkOption {
                      description = "WireGuard public key of the peer, used to match the host WireGuard peer when {option}`services.wgap.host.enable` is enabled";
                      type = str;
                      example = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=";
                    };
                    allowed_ips = mkOption {
                      description = "Allowed IPs of the peer; when unset, derived from the matching host WireGuard peer";
                      type = listOf str;
                      example = [
                        "10.0.0.2/32"
                      ];
                    };
                    fallback = mkOption {
                      description = "What to do when the LAN path to the peer is lost: `keep`, `remove`, or an endpoint to restore (`host:port`)";
                      type = str;
                      default = "keep";
                      example = "203.0.113.2:51820";
                    };
                  };
                  config = {
                    peering_pubkey = mkDefault (cfg.extraPeeringPubkeys.${config.wg_pubkey} or null);
                    allowed_ips = mkDefault (
                      let
                        hostPeer = findFirst (hostPeer: hostPeer.publicKey == config.wg_pubkey) null hostWireguardPeers;
                      in
                      if hostPeer == null then [ ] else hostPeer.allowedIPs
                    );
                  };
                }
              )
            );
            default = [ ];
          };
        };
      };
      default = { };
    };
  };

  config = mkIf cfg.enable {
    services.wgap.settings.peers = mkBefore derivedHostPeers;

    assertions = [
      {
        assertion = !cfg.host.enable || hostWireguardInterface != null;
        message = ''
          services.wgap.host.enable is enabled, but networking.wireguard.interfaces.${cfg.settings.local.interface} is not defined.
          Set services.wgap.settings.local.interface to an interface in networking.wireguard.interfaces.
        '';
      }
      {
        assertion =
          !cfg.host.enable
          || all (
            peer: any (hostPeer: hostPeer.publicKey == peer.wg_pubkey) hostWireguardPeers
          ) cfg.settings.peers;
        message = ''
          services.wgap.settings.peers contains a wg_pubkey that is not a peer of networking.wireguard.interfaces.${cfg.settings.local.interface}.
        '';
      }
      {
        assertion = all (peer: peer.peering_pubkey != null) cfg.settings.peers;
        message = ''
          services.wgap.settings.peers contains a peer without peering_pubkey.
          Set services.wgap.settings.peers.*.peering_pubkey or add the peer's wg_pubkey
          to services.wgap.extraPeeringPubkeys.
        '';
      }
      {
        assertion = all (peer: peer.allowed_ips != [ ]) cfg.settings.peers;
        message = ''
          services.wgap.settings.peers contains a peer without allowed IPs.
          Set services.wgap.settings.peers.*.allowed_ips, or make sure the matching
          networking.wireguard.interfaces peer has allowedIPs.
          wgap requires every peer to have at least one allowed IP.
        '';
      }
      {
        assertion = cfg.settings.local.peer_timeout >= 180 + 2 * cfg.settings.local.discovery_interval;
        message = ''
          services.wgap.settings.local.peer_timeout must be at least 180 + 2 * discovery_interval
          (currently ${toString cfg.settings.local.peer_timeout} < ${
            toString (180 + 2 * cfg.settings.local.discovery_interval)
          }).
        '';
      }
    ];

    warnings = optional (cfg.settings.local.peering_privkey != null) ''
      services.wgap.settings.local.peering_privkey is set.

      This copies the private key into the world-readable Nix store.
      You should never do this in a production setup! It is recommended to use `services.wgap.secretsFile` instead.
    '';

    networking.firewall.allowedUDPPorts = optional cfg.openFirewall port;

    systemd.services.wgap = {
      description = "wgap, a daemon to automatically peer with preconfigured WireGuard peers";
      after = [ "network.target" ] ++ hostWireguardUnits;
      wants = hostWireguardUnits;
      wantedBy = [ "multi-user.target" ];
      restartTriggers = [ cfg.configFile ];
      path = [ pkgs.wireguard-tools ];
      environment.PYTHONUNBUFFERED = "1";
      serviceConfig = {
        Type = "simple";
        ExecStartPre = [ (getExe mergeConfigScript) ];
        ExecStart = "${getExe cfg.package} ${escapeShellArg runtimeConfig}";
        ExecReload = [
          (getExe mergeConfigScript)
          "${pkgs.coreutils}/bin/kill -HUP $MAINPID"
        ];
        EnvironmentFile = cfg.environmentFile;
        RuntimeDirectory = "wgap";
        RuntimeDirectoryMode = "0700";
        WorkingDirectory = runtimeDir;
        Restart = "on-failure";
        AmbientCapabilities = "";
        CapabilityBoundingSet = "CAP_NET_ADMIN";
        LockPersonality = true;
        MountAPIVFS = true;
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateMounts = true;
        PrivateTmp = true;
        ProtectClock = true;
        ProtectControlGroups = "strict";
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProtectSystem = "strict";
        ReadWritePaths = [
          runtimeDir
          "-/run/wireguard"
        ];
        RemoveIPC = true;
        RestrictAddressFamilies = "AF_INET AF_INET6 AF_NETLINK AF_UNIX";
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
        UMask = 27;
      };
    };
  };
}
