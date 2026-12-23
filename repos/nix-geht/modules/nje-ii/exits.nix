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

  # Is there a prettier version?
  indent = n: text: let
    pad = lib.concatStrings (lib.genList (_: " ") n);
    padded = pad + builtins.replaceStrings ["\n"] ["\n${pad}"] text;
  in
    if builtins.hasSuffix "\n${pad}" padded
    then builtins.removeSuffix pad padded
    else padded;

  fileExitLine = e:
    builtins.concatStringsSep " " ([
        e.toUser
        e.toNode
        e.fileName
        e.fileType
        e.spoolType
        e.jobClass
        e.fromUser
        e.fromNode
        e.distribution
        e.spoolDir
        e.action
      ]
      ++ (lib.optionals (e.action == "RUN") e.program));

  cmdExitLine = e:
    builtins.concatStringsSep " " ([
        e.toUser
        e.toNode
        e.fromUser
        e.fromNode
        "C"
        "\"${e.pattern}\""
      ]
      ++ (
        if (e.action == "BUILTIN")
        then ["BUILTIN" e.builtin]
        else ["RUN"] ++ e.program
      ));

  msgExitLine = e:
    builtins.concatStringsSep " " ([
        e.toUser
        e.toNode
        e.fromUser
        e.fromNode
        "M"
      ]
      ++ (
        if (e.action == "RUN")
        then ["RUN"] ++ e.program
        else [e.action]
      ));
in {
  config = lib.mkIf cfg.enable {
    assertions = let
      badFileExitsNoProg = builtins.filter (e: e.action == "RUN" && e.program == []) cfg.fileExits;
      badCmdExitsNoProg = builtins.filter (e: e.action == "RUN" && e.program == []) cfg.cmdExits;
      badCmdExitsNoBuiltin = builtins.filter (e: e.action == "BUILTIN" && e.builtin == null) cfg.cmdExits;
      badMsgExitsNoProg = builtins.filter (e: e.action == "RUN" && e.program == []) cfg.msgExits;
    in [
      {
        assertion = badFileExitsNoProg == [];
        message =
          lib.concatMapStringsSep "\n"
          (e: "services.nje-ii.fileExits: entry has action \"RUN\" but no \"program\" set\n  ${fileExitLine e}")
          badFileExitsNoProg;
      }
      {
        assertion = badCmdExitsNoProg == [];
        message =
          lib.concatMapStringsSep "\n"
          (e: "services.nje-ii.cmdExits: entry has action \"RUN\" but no \"program\" set\n  ${cmdExitLine e}")
          badCmdExitsNoProg;
      }
      {
        assertion = badCmdExitsNoBuiltin == [];
        message =
          lib.concatMapStringsSep "\n"
          (e: "services.nje-ii.cmdExits: entry has action \"BUILTIN\" but no \"builtin\" set (pattern: ${e.pattern})")
          badCmdExitsNoBuiltin;
      }
      {
        assertion = badMsgExitsNoProg == [];
        message =
          lib.concatMapStringsSep "\n"
          (e: "services.nje-ii.msgExits: entry has action \"RUN\" but no \"program\" set\n  ${msgExitLine e}")
          badMsgExitsNoProg;
      }
    ];

    # File exits.
    environment.etc."nje-ii/file-exit.cf".mode = "0644";
    environment.etc."nje-ii/file-exit.cf".text = ''
      # NJE-II file-exit.cf
      # Managed by Nix. Do not edit by hand.
      Spool-Dir: ${spoolDir}
      Postmast-Dir: ${postmastDir}

      Exit-Table:
      ${lib.concatMapStringsSep "\n" fileExitLine cfg.fileExits}
      ${lib.optionalString cfg.mailer ''
        # Handle mail.
        MAILER ${cfg.nodeName} * * PUN M * * * default RUN ${cfg.package}/bin/mailify $SPOOL
        * * * MAIL PUN M * * * default RUN ${cfg.package}/bin/mailify $SPOOL

      ''}
      # Keep the rest.
      * * * * * * * * * default KEEP
    '';

    # Message/Command exits.
    environment.etc."nje-ii/msg-exit.cf".mode = "0644";
    environment.etc."nje-ii/msg-exit.cf".text = ''
      # NJE-II msg-exit.cf
      # Managed by Nix. Do not edit by hand.
      CmdHelpFile: /etc/nje-ii/cmd-help.txt

      # Built-in commands.
      . ${cfg.nodeName} * * C "HIL*FE"             BUILTIN HELP English quick document is available via 'HELP' command.
      . ${cfg.nodeName} * * C "SOS"                BUILTIN HELP English quick document is available via 'HELP' command.
      . ${cfg.nodeName} * * C "H*ELP"              BUILTIN HELP
      . ${cfg.nodeName} * * C "Q*UERY SYS*TEM S"   BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "Q*UERY SYS*TEM"     BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "Q*UERY STAT*S"      BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "Q*UERY *"           BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "Q*UERY * Q*UEUE"    BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY N*AMES"    BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY U*SER *"   BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY U*SER"     BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY LOG"       BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY CPU"       BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY CP*LEVEL"  BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY IND*ICATE" BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CPQ*UERY T*IME"     BUILTIN HARDCODED
      . ${cfg.nodeName} * * C "CP*QUERY T*IME"     BUILTIN ALIAS CPQ $2
      . ${cfg.nodeName} * * C "EC*HO **"           RUN ${cfg.package}/bin/tell -s $FRUSER@$FRNODE *CMD was '$TEXT'

      # Other command exits.
      ${lib.concatMapStringsSep "\n" cmdExitLine cfg.cmdExits}
      ${lib.optionalString cfg.relayCommands ''
        # Allow other nodes to send NMRs to some node via MSG/CMD relay.
        . ${cfg.nodeName} * * C "M * * * **"       BUILTIN HARDCODED
        . ${cfg.nodeName} * * C "MSG * * * **"     BUILTIN HARDCODED
        . ${cfg.nodeName} * * C "M*SG **"          BUILTIN ERROR Too few arguments for the MSG
        . ${cfg.nodeName} * * C "CMD * * **"       BUILTIN HARDCODED
        . ${cfg.nodeName} * * C "CMD **"           BUILTIN ERROR Too few arguments for the CMD

      ''}
      # Default when no other command matches.
      . ${cfg.nodeName} * * C "**"                 BUILTIN ERROR

      # Message exits.
      ECHO ${cfg.nodeName} . * M DISCARD
      ECHO ${cfg.nodeName} * * M RUN ${cfg.package}/bin/tell -u echo $FRUSER@$FRNODE *Got Message: '$TEXT'

      ${lib.concatMapStringsSep "\n" msgExitLine cfg.msgExits}

      # Default when no other message matches.
      * * * * M BRCAST
    '';

    # Help file.
    environment.etc."nje-ii/cmd-help.txt".mode = "0644";
    environment.etc."nje-ii/cmd-help.txt".text = ''
      Commands available on ${cfg.nodeName}:
        Help / HILfe / SOS    - Display this help message
        Query SYStem          - Show line status summary report, and activity
        Query SYStem S        - Same as "Q SYS", but with extra activity data
        Query STATs           - Show line statistics
        Query Nodename        - Show the route entry to that node
        Query linkname A/F    - Available via Query SYStem
        Query linkname Q      - Show 30 first files in queue on the link
        CPQuery Names         - List all users logged on
        CPQuery User          - Report how many users are logged on
        CPQuery User username - Look for a specific username
        CPQuery LOG           - Send the WELCOME message
        CPQuery CPU, CPLEVEL, IND, T - Machine type and time
      ${lib.optionalString cfg.relayCommands (indent 2 ''
        MSG node user text..  - A way to send a NMR to some node via msg relay.
        CMD node text..       - A way to send a NMR to some node via cmd relay.
      '')}
      ${lib.optionalString (lib.any (e: e.help != null) cfg.cmdExits)
        (lib.concatMapStringsSep "\n" (e: "  ${e.help}")
          (lib.filter (e: e.help != null) cfg.cmdExits))}
    '';

    # Trigger njed to reload the exits when changed.
    systemd.services.njed-reload-exits = {
      description = "Reload NJE-II file/cmd exits";
      documentation = ["man:njed(8)"];
      after = ["njed.service"];
      requires = ["njed.service"];
      wantedBy = ["sysinit-reactivation.target"];
      before = ["sysinit-reactivation.target"];

      restartTriggers = [
        config.environment.etc."nje-ii/file-exit.cf".source
        config.environment.etc."nje-ii/msg-exit.cf".source
        config.environment.etc."nje-ii/cmd-help.txt".source
      ];

      serviceConfig =
        {
          Type = "oneshot";
          RemainAfterExit = true;
          User = "nje";
          Group = "nje";
          RuntimeDirectory = "nje-ii";
          RuntimeDirectoryMode = "0750";

          ExecStart = "${cfg.package}/bin/ucp 'RESCAN EXITS'";

          RestrictAddressFamilies = ["AF_UNIX"];
        }
        // hardening;
    };
  };
}
