{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.flibrary-opds;

  defaultStateDir = "/var/lib/flibrary";
  stateDir =
    let
      normalized = lib.removeSuffix "/" (lib.strings.normalizePath (toString cfg.stateDir));
    in
    if normalized == "" then "/" else normalized;
  useStateDirectory = stateDir == defaultStateDir;

  databaseDir = builtins.dirOf (toString cfg.database);
  databaseDirInsideStateDir = lib.hasPrefix "${stateDir}/" "${databaseDir}/";
  useExternalDatabaseDir = databaseDir != "/" && !databaseDirInsideStateDir;

  confDir = "${stateDir}/config/HomeCompa";
  confFile = "${confDir}/FLibrary.conf";

  args = [
    "--database"
    (toString cfg.database)
  ]
  ++ lib.optionals (cfg.collectionName != "") [
    "--name"
    cfg.collectionName
  ]
  ++ lib.optionals (cfg.library != null) [
    "--archives"
    (toString cfg.library)
  ]
  ++ lib.optionals (cfg.inpx != null) [
    "--inpx"
    (toString cfg.inpx)
  ]
  ++ lib.optionals (cfg.additional != null) [
    "--additional"
    (toString cfg.additional)
  ]
  ++ [
    "--log"
    "console"
  ]
  ++ cfg.extraArgs;

  startScript = pkgs.writeShellScript "flibrary-opds-start" ''
    set -eu
    exec ${cfg.package}/bin/opds ${lib.escapeShellArgs args}
  '';
in
{
  options.services.flibrary-opds = {
    enable = lib.mkEnableOption "FLibrary headless OPDS/web server";

    package = lib.mkPackageOption pkgs "flibrary" { };

    user = lib.mkOption {
      type = lib.types.str;
      default = "flibrary";
      description = "User account that runs the service.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "flibrary";
      description = "Group that runs the service.";
    };

    stateDir = lib.mkOption {
      type = lib.types.externalPath;
      default = defaultStateDir;
      description = ''
        Writable directory for the collection database (by default), cache and
        `HomeCompa/FLibrary.conf`. Logs go to the journal because the service
        runs with `--log console`.

        With the default value, the directory is managed by
        {option}`systemd.services.flibrary-opds.serviceConfig.StateDirectory`.
        If you set a custom path, you are responsible for creating the directory
        with the appropriate ownership and permissions. Paths in the Nix store
        are rejected; pass an absolute runtime path as a string.

        The unit uses `ProtectHome=true`, so the directory must not live under
        `/home` or `/root`.
      '';
    };

    privateUsers = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Run the service in a private user namespace.

        The library must be readable by the service user (through its primary
        group) or be world-readable. Inside the namespace, root and the
        service's own user and primary group are mapped to themselves, while
        entries owned by other UIDs/GIDs are mapped to `nobody`; root-owned
        files keep root ownership, but the service still needs the corresponding
        permission bits. Supplementary groups of the service user are not
        mapped. Disable this if the library is owned by another user and cannot
        be made world-readable, or if access must be granted through a
        supplementary group.
      '';
    };

    library = lib.mkOption {
      type = lib.types.nullOr lib.types.externalPath;
      default = null;
      example = "/srv/flibusta";
      description = ''
        Root of the INPX library: the directory that contains
        `flibusta_fb2_local.inpx` and the `*.zip`/`*.7z` book archives.
        May be null once the collection has been created; `library` is only used
        when the collection is first created.

        The directory must be readable by the service user (or world-readable)
        and must not live under `/home` or `/root`, because the unit uses
        `ProtectHome=true`. With {option}`privateUsers` enabled (the default),
        root and the service user/primary group are mapped to themselves; entries
        owned by other UIDs/GIDs are mapped to `nobody` inside the namespace.
      '';
    };

    inpx = lib.mkOption {
      type = lib.types.nullOr lib.types.externalPath;
      default = null;
      example = "/srv/flibusta/flibusta_fb2_local.inpx";
      description = ''
        Explicit path to the `.inpx` index. If null, FLibrary scans
        `library` for `*.inpx` files. Only used when the collection is first
        created; must not live under `/home` or `/root` (see `library`).
      '';
    };

    additional = lib.mkOption {
      type = lib.types.nullOr lib.types.externalPath;
      default = null;
      description = ''
        Optional "additional data" directory (reviews, compilations,
        annotations), as produced by `fliparser` from books-tools. Only used
        when the collection is first created; must not live under `/home` or
        `/root` (see `library`).
      '';
    };

    database = lib.mkOption {
      type = lib.types.externalPath;
      default = "${stateDir}/flibusta.db";
      description = ''
        SQLite collection database. Only used when the collection is first
        created; afterwards the path is stored in `FLibrary.conf`, so changing
        this option while keeping `collectionName` has no effect. If the
        database is inside `stateDir`, its parent directory is created in
        `preStart`. Paths outside `stateDir` are added to `ReadWritePaths`, and
        their parent directory must exist before the service starts. Must not
        be `/` or under `/home`/`/root`.
      '';
    };

    collectionName = lib.mkOption {
      type = lib.types.str;
      default = "flibusta";
      description = ''
        Collection name used to select an existing collection or create a new
        one, and shown in the web UI and OPDS catalog. Keep it stable after the
        first start: changing it makes `opds` take the creation path for the
        same database, which in headless mode can fail or hang. An empty string
        omits `--name` and uses the active collection stored in `FLibrary.conf`.
      '';
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = ''
        Address to bind. Use `127.0.0.1` behind a reverse proxy, or
        `0.0.0.0`/`Any` to expose the service directly. `0.0.0.0` binds IPv4
        only; `Any` binds both IPv4 and IPv6.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 12791;
      description = ''
        TCP port for the HTTP/OPDS server. Ports below 1024 cannot be bound by
        default because the unit drops all capabilities.
      '';
    };

    authenticationHashFile = lib.mkOption {
      type = lib.types.nullOr lib.types.externalPath;
      default = null;
      example = "/run/secrets/flibrary-opds-auth";
      description = ''
        File containing the precomputed value for `opds/Authentication`
        (HTTP Basic auth). It must contain exactly the output of
        `flibrary-opds-hash USER PASSWORD` — 32 lowercase hexadecimal
        characters, computed on the target host.

        The file is loaded as a systemd credential, so it may be root-owned
        (for example, generated by sops-nix under `/run/secrets`). Its contents
        are not copied to the Nix store. Restart the service after changing
        the file. Pass an absolute string path outside the Nix store; path
        literals are rejected so secrets cannot be copied to the store.

        When null, the built-in HTTP Basic authentication is disabled.
      '';
    };

    enableSimpleWeb = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Serve the simple HTML reader at `/web`.";
    };

    enableReactApp = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Serve the React catalog/reader at `/`.";
    };

    enableOpds = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Serve the OPDS catalog at `/opds`.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open `port` in the NixOS firewall.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "--additional"
        "/srv/flibusta/additional"
      ];
      description = "Extra arguments passed to `opds`.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = stateDir != "/";
        message = "services.flibrary-opds.stateDir must not be /";
      }
      {
        assertion = stateDir == "/" || databaseDir != "/";
        message = "services.flibrary-opds.database must not be placed directly under /";
      }
    ];

    users.users = lib.mkIf (cfg.user == "flibrary") {
      flibrary = {
        description = "FLibrary OPDS service user";
        isSystemUser = true;
        group = cfg.group;
      };
    };

    users.groups = lib.mkIf (cfg.group == "flibrary") {
      flibrary = { };
    };

    systemd.services.flibrary-opds = {
      description = "FLibrary OPDS/web server";
      documentation = [ "https://github.com/heimdallr/books" ];
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      wants = [ "network.target" ];

      environment = {
        HOME = stateDir;
        XDG_CONFIG_HOME = "${stateDir}/config";
        XDG_DATA_HOME = "${stateDir}/share";
        XDG_CACHE_HOME = "${stateDir}/cache";
        LANG = "C.UTF-8";
        LC_ALL = "C.UTF-8";
      };

      preStart = ''
        set -eu
        mkdir -p ${lib.escapeShellArg confDir} \
                 ${lib.escapeShellArg "${stateDir}/share"} \
                 ${lib.escapeShellArg "${stateDir}/cache"} \
                 ${lib.escapeShellArg databaseDir}
        touch ${lib.escapeShellArg confFile}

        ${pkgs.crudini}/bin/crudini --set ${lib.escapeShellArg confFile} opds host ${lib.escapeShellArg cfg.host}
        ${pkgs.crudini}/bin/crudini --set ${lib.escapeShellArg confFile} opds port ${toString cfg.port}
        ${pkgs.crudini}/bin/crudini --set ${lib.escapeShellArg confFile} opds SimpleWebEnabled ${lib.boolToString cfg.enableSimpleWeb}
        ${pkgs.crudini}/bin/crudini --set ${lib.escapeShellArg confFile} opds ReactAppEnabled ${lib.boolToString cfg.enableReactApp}
        ${pkgs.crudini}/bin/crudini --set ${lib.escapeShellArg confFile} opds OpdsEnabled ${lib.boolToString cfg.enableOpds}
      ''
      + lib.optionalString (cfg.authenticationHashFile == null) ''
        ${pkgs.crudini}/bin/crudini --del ${lib.escapeShellArg confFile} opds Authentication || true
      ''
      + lib.optionalString (cfg.authenticationHashFile != null) ''
        auth_file="''${CREDENTIALS_DIRECTORY:?}/flibrary-opds-auth"
        [ -r "$auth_file" ] || {
          echo "missing systemd credential: $auth_file" >&2
          exit 1
        }
        auth_hash="$(tr -d '[:space:]' < "$auth_file")"
        case "$auth_hash" in
          *[!0-9a-f]* | "")
            echo "invalid authentication hash in $auth_file: expected 32 lowercase hex characters" >&2
            exit 1
            ;;
        esac
        [ "''${#auth_hash}" -eq 32 ] || {
          echo "invalid authentication hash length in $auth_file" >&2
          exit 1
        }
        ${pkgs.crudini}/bin/crudini --set ${lib.escapeShellArg confFile} opds Authentication "$auth_hash"
      '';

      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = stateDir;
        ExecStart = startScript;
        LoadCredential = lib.mkIf (cfg.authenticationHashFile != null) [
          "flibrary-opds-auth:${toString cfg.authenticationHashFile}"
        ];
        Restart = "on-failure";
        RestartSec = 5;
        LimitNOFILE = 65536;
        NoNewPrivileges = true;
        LockPersonality = true;
        RemoveIPC = true;
        StateDirectory = lib.mkIf useStateDirectory "flibrary";
        StateDirectoryMode = lib.mkIf useStateDirectory "0700";
        ReadWritePaths = lib.unique (
          lib.optional (!useStateDirectory) stateDir ++ lib.optional useExternalDatabaseDir databaseDir
        );
        ProtectSystem = "strict";
        PrivateUsers = cfg.privateUsers;
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectHostname = true;
        ProtectClock = true;
        UMask = "0077";
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        ProtectProc = "invisible";
        SystemCallFilter = [
          " " # Clear the SystemCallFilter existing definitions
          "~@reboot"
          "~@swap"
          "~@obsolete"
          "~@mount"
          "~@module"
          "~@debug"
          "~@cpu-emulation"
          "~@clock"
          "~@raw-io"
          "~@privileged"
          "~@resources"
        ];
        CapabilityBoundingSet = [
          " " # Reset all capabilities to an empty set
        ];
        RestrictAddressFamilies = [
          " " # Clear the RestrictAddressFamilies existing definitions
          "none" # Remove all address families
          "AF_UNIX"
          "AF_INET"
          "AF_INET6"
        ];
        DevicePolicy = "closed";
        ProtectKernelLogs = true;
        SystemCallArchitectures = "native";
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
      };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];
  };
}
