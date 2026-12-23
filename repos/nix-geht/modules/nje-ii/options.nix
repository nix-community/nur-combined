{
  lib,
  pkgs,
  config,
  ...
}: let
  cfg = config.services.nje-ii;
  inherit (lib) mkOption mkEnableOption types;

  # User/node type.
  typeIdent = types.strMatching "^[A-Z0-9]{1,8}$";
  # User/node wildcard, which allows specifying any or blank in addition to fixed string match.
  typeIdentPattern = types.strMatching "^([A-Z0-9]{1,8}|\\*|\\.)$";
  # User@Node address
  typeAddress = types.strMatching "^[A-Z0-9]{1,8}@[A-Z0-9]{1,8}$";

  # Job class - single character, but allows wildcard.
  typeJobClass = types.strMatching "^[A-Z*]$";

  # Match bare IPv4.
  # Can't use backreferences, \b, \d, etc.. as it's just C++ std::regex. Sucks.
  typeIPv4 = types.strMatching "^(25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})(\\.(25[0-5]|2[0-4][0-9]|1?[0-9]{1,2})){3}$";

  # Exit-table pattern: '*' matches any, '.' matches blank,
  # anything else matches exactly.
  mkPatternOption = name:
    mkOption {
      type = typeIdentPattern;
      default = "*";
      description = ''
        ${name} pattern to match.
        '*' matches any, '.' matches blank recipient, anything else matches exactly.
      '';
    };

  lineSubmodule = types.submodule {
    options = {
      name = mkOption {
        type = typeIdent;
        description = "Remote node name: 1 to 8 character alphanumeric uppercase string.";
      };
      addr = mkOption {
        type = typeIPv4;
        description = "IPv4 of remote node.";
      };
      port = mkOption {
        type = types.ints.between 1 65535;
        default = 175;
        description = "Remote NJE TCP port.";
      };

      bufSize = mkOption {
        # read_config.c: BUFSIZE  Number  (more than 400 and 20 less than MAX_BUF_SIZE)
        type = types.ints.between 400 10220;
        default = 1024;
        description = "Buffer size for the line. Must be between 400 and 10220.";
      };
      tcpSize = mkOption {
        # read_config.c parses this with %d into a C int.
        type = types.ints.positive;
        default = 8192;
        description = "TCP send buffer size.";
      };
      maxStreams = mkOption {
        type = types.ints.between 1 7;
        default = 7;
        description = "Maximum number of TCP sessions to establish for this line.";
      };
      timeout = mkOption {
        type = types.ints.between 1 60;
        default = 3;
        description = "Timeout in seconds.";
      };
    };
  };

  fileExitSubmodule = types.submodule {
    options = {
      toUser = mkPatternOption "Destination user";
      toNode = mkPatternOption "Destination node";
      fileName = mkPatternOption "File name";
      fileType = mkPatternOption "File type";
      spoolType = mkOption {
        type = types.enum ["*" "SYSIN" "PRINT" "PUNCH"];
        default = "*";
        description = "Spool type to match.";
      };
      jobClass = mkOption {
        type = typeJobClass;
        default = "*";
        description = "Job class to match. One character, or '*' for any.";
      };
      fromUser = mkPatternOption "Sender user";
      fromNode = mkPatternOption "Sender node";
      distribution = mkPatternOption "Distribution name";
      spoolDir = mkOption {
        type = types.str;
        default = "default";
        description = "Alternate spool directory path, or 'default'.";
      };
      action = mkOption {
        type = types.enum ["KEEP" "DISCARD" "RUN"];
        description = ''
          What to do with a matching file.
          'KEEP' keeps it, 'DISCARD' deletes it, 'RUN' executes a program.
        '';
      };
      program = mkOption {
        type = types.listOf types.str;
        default = [];
        description = ''
          Commandline for 'RUN' action.
          Run without a shell, force-split on spaces, no quoting necessary, but has some shell-esque variables replaced:
          $SPOOL, $TOUSER, $TONODE, $FRUSER, $FRNODE,
          $FNAME, $FTYPE, $CLASS, $TAG, $SPTYPE

          These are NOT passed as environment variables.
        '';
      };
    };
  };

  cmdExitSubmodule = types.submodule {
    options = {
      toUser = mkPatternOption "Destination user";
      toNode = mkPatternOption "Destination node";
      fromUser = mkPatternOption "Sender user";
      fromNode = mkPatternOption "Sender node";
      pattern = mkOption {
        type = types.str;
        description = "Command pattern to match.";
      };
      action = mkOption {
        type = types.enum ["BUILTIN" "RUN"];
        description = ''
          Action to take when a command matches.
          'BUILTIN' runs a built-in action, 'RUN' executes a program.
        '';
      };
      builtin = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Arguments for 'BUILTIN' action, like 'HELP', 'HARDCODED', 'ERROR' and 'ALIAS'.";
      };
      program = mkOption {
        type = types.listOf types.str;
        default = [];
        description = ''
          Commandline for 'RUN' action.
          Run without a shell, force-split on spaces, no quoting necessary, but has some shell-esque variables replaced:
          $SPOOL, $TOUSER, $TONODE, $FRUSER, $FRNODE,
          $FNAME, $FTYPE, $CLASS, $TAG, $SPTYPE

          These are NOT passed as environment variables.
        '';
      };
      help = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Optional help-text to append to HELP command.";
      };
    };
  };

  msgExitSubmodule = types.submodule {
    options = {
      toUser = mkPatternOption "Destination user";
      toNode = mkPatternOption "Destination node";
      fromUser = mkPatternOption "Sender user";
      fromNode = mkPatternOption "Sender node";
      action = mkOption {
        type = types.enum ["BRCAST" "RUN" "DISCARD"];
        description = ''
          Action to take when a message matches.
          'BRCAST' sends the message to all ttys of a logged-in user, 'RUN' executes a program,
          'DISCARD' just throws the message away.
        '';
      };
      program = mkOption {
        type = types.listOf types.str;
        default = [];
        description = ''
          Commandline for 'RUN' action.
          Run without a shell, force-split on spaces, no quoting necessary, but has some shell-esque variables replaced:
          $SPOOL, $TOUSER, $TONODE, $FRUSER, $FRNODE,
          $FNAME, $FTYPE, $CLASS, $TAG, $SPTYPE

          These are NOT passed as environment variables.
        '';
      };
    };
  };
in {
  options.services.nje-ii = {
    enable = mkEnableOption "NJE-II (RSCS emulator)";
    openFirewall = mkEnableOption "firewall rules allowing access to tcp port 175";
    package = mkOption {
      type = types.package;
      default = pkgs.callPackage ../../pkgs/nje-ii.nix {};
      defaultText = "pkgs.nje-ii";
      description = "NJE-II package to use.";
    };

    # Daemon options in nje.cf
    nodeName = mkOption {
      type = typeIdent;
      description = "Local node name: 1 to 8 character alphanumeric uppercase string.";
      example = "NIXOS1";
    };
    ipAddress = mkOption {
      type = typeIPv4;
      description = "IPv4 address of this machine, used for identifying to other nodes.";
      example = "192.168.1.123";
    };
    informUsers = mkOption {
      type = types.listOf typeAddress;
      default = [];
      description = "Users to inform when lines connect or disconnect.";
    };
    defaultRoute = mkOption {
      type = types.nullOr typeIdent;
      default = null;
      description = "Node to route traffic for unknown destinations to.";
    };
    logLevel = mkOption {
      type = types.ints.between 1 6;
      default = 2;
      description = "Log level for njed, 1-6.";
    };

    mailer = mkEnableOption "file exits for handling NJE/BITNET mail";
    relayCommands = mkEnableOption "relay commands (CMD, MSG) to let remote systems invoke commands/messages indirectly";

    extraRoutes = mkOption {
      type = types.nullOr types.lines;
      default = null;
      description = "Extra ROUTEs to put into the routing table header: ROUTE <node> <link> [ASCII/EBCDIC]";
      example = ''
        ROUTE NIXOS2 LABGW ASCII
        ROUTE NIXOS3 LABGW ASCII
      '';
    };

    lines = mkOption {
      type = types.nonEmptyListOf lineSubmodule;
      description = "Links to remote nodes. Must have at least one.";
      example = [
        {
          name = "NIXOS2";
          addr = "192.168.1.2";
        }
      ];
    };

    fileExits = mkOption {
      type = types.listOf fileExitSubmodule;
      default = [];
      description = ''
        Additional file-exit.cf entries.
        These are written before the default catch-all.
      '';
    };
    cmdExits = mkOption {
      type = types.listOf cmdExitSubmodule;
      default = [];
      description = ''
        Additional msg-exit.cf command entries.
        These are written before the default catch-all.
      '';
    };
    msgExits = mkOption {
      type = types.listOf msgExitSubmodule;
      default = [];
      description = ''
        Additional msg-exit.cf message entries.
        These are written before the default catch-all.
      '';
    };
  };
}
