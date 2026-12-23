{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.nje-ii;
  hardening = import ./hardening.nix;

  spoolDir = "/var/spool/bitnet";
  postmastDir = "${spoolDir}/POSTMAST";
  logFile = "/var/log/bitnet.log";
  acctFile = "/var/log/bitnet.acct";
  cmdSocket = "/run/nje-ii/cmd.sock";

  stateDir = "/var/lib/nje-ii";
  routeTable = "${stateDir}/nje.route";
  headerFile = "/etc/nje-ii/njeroutes.header";
  netinitFile = "${stateDir}/njeroutes.netinit";

  njedReady = pkgs.writeShellScriptBin "njed-wait-ready" ''
    i=0
    while [ "$i" -lt 150 ]; do
      if [ -s "${spoolDir}/.socket.key" ] && ${lib.getExe pkgs.netcat} -Uz "${cmdSocket}" 2>/dev/null; then
        exit 0
      fi
      i=$((i + 1))
      sleep 0.2
    done
    echo "njed-wait-ready: daemon did not become ready in time" >&2
    exit 1
  '';

  netinitTemplate = pkgs.writeText "njeroutes-netinit-template.txt" ''
    # NJE-II routing table.
    #
    # Add one line per remote NJE node, same format as IBM RSCS V1:
    #
    #   ROUTE <node> <link> [desc..]
    #
    # Examples:
    #   ROUTE VERS1305 YAGI     EARN     NL
    #   ROUTE FINFUN   FIGBOX   EARN     FI
    #   ROUTE LINUX2   LINUX1
    #
  '';

  lineBlock = i: line: ''
    LINE ${toString i} ${line.name}
      TYPE        UNIX_TCP
      TCPNAME     ${line.addr}
      IPPORT      ${toString line.port}
      BUFSIZE     ${toString line.bufSize}
      TCP-SIZE    ${toString line.tcpSize}
      MAX-STREAMS ${toString line.maxStreams}
      TIMEOUT     ${toString line.timeout}
  '';
in {
  imports = [
    ./options.nix
    ./exits.nix
    ./firewall.nix
  ];

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = (builtins.length cfg.lines) <= 10;
        message = "services.nje-ii.lines: at most 10 lines are supported by NJE-II (ABSMAX_LINES).";
      }
      {
        assertion = (builtins.length cfg.informUsers) <= 8;
        message = "services.nje-ii.informUsers: at most 8 users are supported by NJE-II (MAX_INFORM).";
      }
      {
        assertion = (lib.unique (map (l: l.name) cfg.lines)) == (map (l: l.name) cfg.lines);
        message = "services.nje-ii.lines: line names must be unique.";
      }
      {
        assertion = (lib.unique (map (l: l.addr) cfg.lines)) == (map (l: l.addr) cfg.lines);
        message = "services.nje-ii.lines: line addresses must be unique.";
      }
    ];

    users.groups.nje = {};
    users.users.nje = {
      description = "NJE-II daemon";
      isSystemUser = true;
      group = "nje";
      home = stateDir;
    };

    systemd.tmpfiles.rules = [
      "d ${spoolDir} 2770 nje nje - -"
      "d ${postmastDir} 2770 nje nje - -"
      "d ${stateDir} 0755 nje nje - -"
      "f ${logFile} 0640 nje nje - -"
      "f ${acctFile} 0640 nje nje - -"
    ];

    # Main config.
    environment.etc."nje-ii/main.cf".mode = "0644";
    environment.etc."nje-ii/main.cf".text = ''
      # NJE-II configuration file.
      # Managed by Nix. Do not edit by hand.

      # Basic config.
      NAME       ${cfg.nodeName}
      IPADDRESS  ${cfg.ipAddress}
      LLEVEL     ${toString cfg.logLevel}
      ${lib.optionalString (cfg.defaultRoute != null) "DEFAULT-ROUTE ${cfg.defaultRoute}"}
      ${lib.concatMapStringsSep "\n" (u: "INFORM ${u}") cfg.informUsers}

      # Directories and files.
      QUEUE      ${spoolDir}
      CMDMAILBOX S ${cmdSocket}
      LOG        ${logFile}
      RSCSACCT   ${acctFile}
      TABLE      ${routeTable}
      FILEEXITS  /etc/nje-ii/file-exit.cf
      MSGEXITS   /etc/nje-ii/msg-exit.cf

      # Lines.
      ${builtins.concatStringsSep "\n\n" (builtins.genList
        (i: lineBlock i (builtins.elemAt cfg.lines i))
        (builtins.length cfg.lines))}
    '';

    # Routes.
    environment.etc."nje-ii/njeroutes.header".mode = "0644";
    environment.etc."nje-ii/njeroutes.header".text = ''
      # NJE-II routing table header.
      # Managed by Nix. Do not edit by hand.

      ROUTE ${cfg.nodeName} LOCAL ASCII

      ${lib.optionalString (cfg.extraRoutes != null) cfg.extraRoutes}
    '';

    systemd.services.njed-seed = {
      description = "NJE-II initial seed";
      documentation = ["man:njeroutes(8)"];
      wantedBy = ["multi-user.target"];
      before = ["njed.service"];
      after = ["systemd-tmpfiles-setup.service"];

      serviceConfig =
        {
          Type = "oneshot";
          RemainAfterExit = true;
          User = "nje";
          Group = "nje";
          RuntimeDirectory = "nje-ii";
          RuntimeDirectoryMode = "0750";

          ReadWritePaths = [stateDir spoolDir];
          RestrictAddressFamilies = ["AF_UNIX"];
        }
        // hardening;

      script = ''
        test -f ${netinitFile} || install -m 0644 ${netinitTemplate} ${netinitFile}
        ${cfg.package}/bin/njeroutes ${headerFile} ${netinitFile} ${routeTable}
      '';
    };

    systemd.services.njed-reload-routes = {
      description = "Regenerate and reload NJE-II route database";
      documentation = ["man:njeroutes(8)"];
      after = ["njed.service"];
      requires = ["njed.service"];

      serviceConfig =
        {
          Type = "oneshot";
          RemainAfterExit = true;
          User = "nje";
          Group = "nje";
          RuntimeDirectory = "nje-ii";
          RuntimeDirectoryMode = "0750";

          ExecStart = [
            "${cfg.package}/bin/njeroutes ${headerFile} ${netinitFile} ${routeTable}"
            "${cfg.package}/bin/ucp 'RESCAN ROUTE'"
          ];

          ReadWritePaths = [stateDir spoolDir];
          RestrictAddressFamilies = ["AF_UNIX"];
        }
        // hardening;
    };

    systemd.paths.njed-routes = {
      description = "Trigger njed-reload-routes.service when header or netinit files change";
      wantedBy = ["multi-user.target"];
      partOf = ["njed-reload-routes.service"];
      pathConfig = {
        Unit = "njed-reload-routes.service";
        PathChanged = [
          headerFile
          netinitFile
        ];
      };
    };

    # Main daemon.
    systemd.services.njed = {
      description = "NJE-II (RSCS emulator)";
      documentation = ["man:njed(8)" "man:receive(8)" "man:qrdr(8)" "man:mailify(8)"];
      wantedBy = ["multi-user.target"];
      after = ["network.target" "njed-seed.service"];
      requires = ["njed-seed.service"];
      startLimitIntervalSec = 300;
      startLimitBurst = 3;

      path = [cfg.package];
      restartTriggers = [
        config.environment.etc."nje-ii/main.cf".source
      ];
      serviceConfig =
        {
          Type = "simple";
          Group = "nje";
          RuntimeDirectory = "nje-ii";
          RuntimeDirectoryMode = "0750";
          Restart = "on-failure";
          RestartSec = "10";

          ExecStart = "${cfg.package}/bin/njed ${toString cfg.logLevel} foreground";
          ExecStartPost = "${lib.getExe njedReady}";
          TimeoutStartSec = "30";
          ExecStop = "${cfg.package}/bin/ucp SHUTDOWN";
          TimeoutStopSec = "30";

          AssertPathExists = [routeTable "/etc/nje-ii/file-exit.cf" "/etc/nje-ii/msg-exit.cf"];

          ReadWritePaths = [spoolDir stateDir logFile acctFile];
          RestrictAddressFamilies = [
            "AF_UNIX"
            "AF_INET"
            "AF_INET6"
          ];
          # njed chowns/chmods spool files.
          # @system-service excludes @chown and does not cover chmod.
          SystemCallFilter = [
            "@system-service"
            "@chown"
            "chmod"
            "~@privileged"
          ];
        }
        // hardening;
    };

    environment.systemPackages = [cfg.package njedReady];
  };
}
