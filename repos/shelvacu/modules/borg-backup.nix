{
  config,
  vaculib,
  pkgs,
  lib,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.vacu.backup;
  commonServiceConfig = {
    Type = "oneshot";
    StateDirectory = "auto-borg";
    CacheDirectory = "auto-borg";
    ReadOnlyPaths = [ cfg.keyPath ];

    User = cfg.user;
    Group = cfg.user;

    LockPersonality = true;
    MemoryDenyWriteExecute = true;
    PrivateDevices = true;
    # PrivateUsers = true;
    ProcSubset = "pid";
    PrivateTmp = true;
    ProtectClock = true;
    ProtectControlGroups = true;
    ProtectHome = true;
    ProtectHostname = true;
    ProtectKernelLogs = true;
    ProtectKernelModules = true;
    ProtectKernelTunables = true;
    ProtectProc = "invisible";
    ProtectSystem = "strict";
    RestrictAddressFamilies = [
      "AF_INET"
      "AF_INET6"
    ];
    RestrictNamespaces = true;
    RestrictRealtime = true;
    RestrictSUIDSGID = true;
    SystemCallArchitectures = "native";
    SystemCallFilter = [
      "@system-service"
      "~@privileged"
    ];
    UMask = vaculib.maskStr { user = "allow"; };
    AmbientCapabilities = [ "CAP_DAC_READ_SEARCH" ];
    CapabilityBoundingSet = [ "CAP_DAC_READ_SEARCH" ];
  };
in
{
  options.vacu.backup = {
    user = mkOption {
      type = types.str;
      default = "autoborger";
    };
    rsyncUser = mkOption {
      type = types.str;
      default = "fm2382";
    };
    rsyncHost = mkOption {
      type = types.str;
      default = "${cfg.rsyncUser}.rsync.net";
      defaultText = "(output)";
    };
    repoPath = mkOption {
      type = types.str;
      example = "liam-backup";
    };
    repo = mkOption {
      type = types.str;
      default = "${cfg.rsyncUser}@${cfg.rsyncHost}:borg-repos/${cfg.repoPath}";
      defaultText = "(output)";
    };
    package = mkOption {
      type = types.package;
      default = pkgs.borgbackup;
      defaultText = "pkgs.borgbackup";
    };
    cmd = mkOption {
      type = types.path;
      default = lib.getExe cfg.package;
      defaultText = "lib.getExe cfg.package";
    };
    paths = mkOption {
      type = types.listOf types.path;
      default = [ ];
    };
    rotateJournal = mkOption {
      type = types.bool;
      default = lib.any (p: lib.hasPrefix "${p}/" "/var/log/journal/") cfg.paths;
      defaultText = "whether paths includes /var/log/journal";
      description = "Rotate the journal before backing up, and skip the active journal files, so borg only reads immutable archives.";
    };
    keyName = mkOption { type = types.str; };
    keyPath = mkOption {
      type = types.path;
      default = config.sops.secrets.${cfg.keyName}.path;
      defaultText = "(out)";
    };
  };
  config = {
    vacu.assertions = lib.singleton {
      assertion =
        (lib.versionAtLeast cfg.package.version "1.4.0")
        && !(lib.versionAtLeast cfg.package.version "1.5.0");
      message = "Only for version 1.4.x";
      fatal = true;
    };

    sops.secrets.${cfg.keyName} = { };

    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.user;
      home = "/var/lib/auto-borg";
    };
    users.groups.${cfg.user} = { };
    systemd.services.auto-borg-gen-key = {
      script = ''
        set -euo pipefail
        ${lib.optionalString config.vacu.underTest "${pkgs.openssh}/bin/ssh -oBatchMode=yes -oStrictHostKeyChecking=accept-new ${cfg.rsyncHost} || true"}
        ${pkgs.openssh}/bin/ssh-keygen -t ed25519 -f "$STATE_DIRECTORY"/id_ed25519 -N ""
      '';
      serviceConfig = commonServiceConfig;
    };
    systemd.services.auto-borg = {
      script = ''
        set -euo pipefail
        # makes a date like 2025-04-15_21-24-29_UTC
        dashed_date="$(date -u '+%F_%H-%M-%S_%Z')"
        archive_name="vacu-auto-backup--$dashed_date"
        export BORG_PASSPHRASE
        BORG_PASSPHRASE="$(cat ${lib.escapeShellArg cfg.keyPath})"
        export BORG_REMOTE_PATH="borg14"
        export BORG_RSH="${pkgs.openssh}/bin/ssh -o BatchMode=yes -i $STATE_DIRECTORY/id_ed25519"
        export BORG_REPO=${lib.escapeShellArg cfg.repo}
        export BORG_CACHE_DIR="$CACHE_DIRECTORY/borg"
        export BORG_CONFIG_DIR="$STATE_DIRECTORY/borg"
        cmd=(
          ${lib.escapeShellArg cfg.cmd}
          create
          --show-rc
          --verbose
          --show-version
          --stats
          --atime
          ${lib.optionalString cfg.rotateJournal "--exclude 're:^var/log/journal/[^/]+/[^@/]+\\.journal$'"}
          "::$archive_name"
          ${lib.escapeShellArgs cfg.paths}
        )
        "''${cmd[@]}"
      '';
      serviceConfig = commonServiceConfig // {
        ReadOnlyPaths = lib.mkDefault (cfg.paths ++ [ cfg.keyPath ]);
        ExecStartPre = lib.mkIf cfg.rotateJournal "+${config.systemd.package}/bin/journalctl --rotate";
      };
    };
    systemd.timers.auto-borg = {
      enable = !config.vacu.underTest;
      wantedBy = [ "timers.target" ];
      # run every day at a random time between 3am and 4am, los angeles time
      timerConfig = {
        OnCalendar = "*-*-* 03:00:00 America/Los_Angeles";
        RandomizedDelaySec = 3600;
      };
    };
  };
}
