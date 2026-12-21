{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.magpie;
  jsonFormat = pkgs.formats.json { };
  absolutePath = lib.types.strMatching "/.*";

  mcpServerModule = lib.types.submodule {
    freeformType = jsonFormat.type;
    options = {
      transport = lib.mkOption {
        type = lib.types.enum [
          "stdio"
          "http"
        ];
        description = "Transport type for the MCP server.";
      };

      command = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Executable command for a stdio MCP server.";
      };

      args = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        description = "Command-line arguments for a stdio MCP server.";
      };

      env = lib.mkOption {
        type = lib.types.nullOr (lib.types.attrsOf lib.types.str);
        default = null;
        description = "Non-secret environment variables for a stdio MCP server.";
      };

      url = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Endpoint URL for an HTTP MCP server.";
      };

      headers = lib.mkOption {
        type = lib.types.nullOr (lib.types.attrsOf lib.types.str);
        default = null;
        description = "Non-secret HTTP headers for an HTTP MCP server.";
      };

      agents = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Agents that receive this MCP server.";
      };

      local = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = "Keep this MCP server local to this machine (excluded from Magpie Sync).";
      };

      hub = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.enum [
            "shared"
            "direct"
          ]
        );
        default = null;
        description = "Routing mode when MCP hub is enabled.";
      };

      startupTimeout = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = "Startup timeout in seconds.";
      };

      callTimeout = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = "Tool call timeout in seconds.";
      };

      idleTimeout = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = "Idle shutdown timeout in seconds.";
      };
    };
  };

  instructionSetModule = lib.types.submodule (
    { name, ... }:
    {
      options = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether this instruction set is enabled (`on` in library.json).";
        };

        name = lib.mkOption {
          type = lib.types.str;
          default = if name == "default" then "" else name;
          description = "Display name for the instruction set.";
        };

        text = lib.mkOption {
          type = lib.types.lines;
          default = "";
          description = "Inline Markdown content for this instruction set. Merges across modules by line.";
        };

        source = lib.mkOption {
          type = lib.types.nullOr lib.types.path;
          default = null;
          description = "File whose content is copied into this instruction set. Mutually exclusive with `text` and `file`.";
        };

        file = lib.mkOption {
          type = lib.types.nullOr absolutePath;
          default = null;
          description = "External file path referenced directly by Magpie (`InstrSet.file`). Mutually exclusive with `text` and `source`.";
        };

        agents = lib.mkOption {
          type = lib.types.nullOr (lib.types.listOf lib.types.str);
          default = null;
          description = "Subset of enabled instruction agents receiving this set. Null applies to all enabled instruction agents.";
        };
      };
    }
  );

  validSetId =
    id:
    id != ""
    && builtins.match ".*[/\\\\:*?\"<>|].*" id == null
    && builtins.match "[. ].*|.*[. ]" id == null;

  instructionSetSources =
    s:
    (if s.text != "" then 1 else 0)
    + (if s.source != null then 1 else 0)
    + (if s.file != null then 1 else 0);

  declaredInstructionSets = lib.mapAttrs (_: s: {
    inherit (s)
      enable
      name
      agents
      file
      ;
    text = if s.source != null then builtins.readFile s.source else s.text;
  }) cfg.instructions.sets;

  declaredSettings = lib.filterAttrs (_: value: value != null) (
    if builtins.isAttrs cfg.settings then cfg.settings else { }
  );

  manifest = {
    inherit (cfg) validateSettings plugins;
    settings = declaredSettings;
    mcp = {
      inherit (cfg.mcp) hub sync servers;
    };
    instructions = {
      inherit (cfg.instructions) agents memory sync;
      sets = declaredInstructionSets;
    };
    rtk = {
      inherit (cfg.rtk) agents;
    };
  };

  manifestJson = pkgs.writeText "magpie-home-manifest.json" (builtins.toJSON manifest);

  configureArgs = [
    "${pkgs.python3}/bin/python3"
    "${./magpie-configure.py}"
    "--home-manifest"
    "${manifestJson}"
    "--config-dir"
    "${config.xdg.configHome}/magpie"
  ]
  ++ lib.optionals (cfg.settingsFile != null) [
    "--settings-file"
    cfg.settingsFile
  ]
  ++ lib.optionals (cfg.package != null) [
    "--magpie-bin"
    (lib.getExe' cfg.package "magpie")
  ];
in
{
  options.programs.magpie = {
    enable = lib.mkEnableOption "Magpie user configuration management";

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = (pkgs.nur.davinci42 or (import ../. { inherit pkgs; })).magpie;
      defaultText = lib.literalExpression "pkgs.nur.davinci42.magpie";
      description = ''
        Magpie CLI package to install and use for validation, MCP sync, RTK hooks
        and plugin management. Set to null to rely on an existing magpie binary on
        PATH or /Applications/Magpie.app/Contents/MacOS/magpie.
      '';
    };

    validateSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Validate declared settings keys, types and choices against
        `magpie settings list --json` during activation when a Magpie CLI is available.
      '';
    };

    settings = lib.mkOption {
      inherit (jsonFormat) type;
      default = { };
      example = {
        redact = true;
        redactPersonal = false;
        redactShape = false;
        maskAlert = false;
        chinaMirror = true;
      };
      description = ''
        Declarative Magpie settings synchronized into settings.json (including
        MASK/redaction keys). Tracked separately from system service modules in
        .nix-hm-managed.json so both can coexist without pruning each other's keys.
        Do not put secrets here; use settingsFile instead.
      '';
    };

    settingsFile = lib.mkOption {
      type = lib.types.nullOr absolutePath;
      default = null;
      example = "/run/secrets/magpie-settings.json";
      description = ''
        Runtime JSON object of secret or additional settings.json keys, kept
        outside the Nix store. Keys must not duplicate settings.
      '';
    };

    mcp = {
      hub = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        example = true;
        description = "Enable or disable Magpie MCP Hub (`mcpHub` in library.json).";
      };

      sync = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run `magpie library sync` after updating library.json when CLI is available.";
      };

      servers = lib.mkOption {
        type = lib.types.attrsOf mcpServerModule;
        default = { };
        example = {
          superlogical = {
            transport = "http";
            url = "https://www.superlogical.com/rex/community-mcp";
            agents = [
              "crush"
              "zed"
            ];
          };
        };
        description = ''
          MCP servers synchronized into library.json by name. Unmanaged servers
          and runtime fields (such as applied and seenSkills) remain untouched.
        '';
      };
    };

    instructions = {
      agents = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf lib.types.str);
        default = null;
        example = [ "crush" ];
        description = ''
          Agents that receive shared Magpie library instructions. Merges across
          modules when set; leave null to leave instructions.agents unmanaged.
        '';
      };

      memory = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        example = false;
        description = ''
          Whether Magpie appends its memory digest to synced instructions
          (`noMemory = false` when true, `noMemory = true` when false).
        '';
      };

      sync = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run `magpie library sync` after updating instructions when CLI is available.";
      };

      sets = lib.mkOption {
        type = lib.types.attrsOf instructionSetModule;
        default = { };
        example = {
          base.text = "Always explain tradeoffs concisely.";
        };
        description = ''
          Named instruction sets synchronized into library.json and
          library/instruction-sets/<id>.md (or library/instructions.md for
          "default"). Unmanaged sets remain untouched.
        '';
      };
    };

    rtk = {
      agents = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [
          "claude"
          "codex"
        ];
        description = ''
          Agents to enable RTK shell hooks for via `magpie library rtk on|off`.
          Removed agents are automatically disabled on the next activation.
        '';
      };
    };

    plugins = lib.mkOption {
      type = lib.types.attrsOf jsonFormat.type;
      default = { };
      example = {
        "@magpie-community/page-day-card@latest" = {
          bg = "none";
          blur = 0;
          dim = 0;
          image = "";
          pad = 76;
        };
      };
      description = ''
        Third-party Magpie plugins keyed by package spec with their options object.
        New plugins are installed via `magpie plugin add`, removed ones via
        `magpie plugin rm`, and options are synchronized into plugins.json.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = builtins.isAttrs cfg.settings;
        message = "programs.magpie.settings must be an attribute set.";
      }
      {
        assertion = lib.all (
          server:
          (server.transport == "stdio" && server.command != null)
          || (server.transport == "http" && server.url != null)
        ) (lib.attrValues cfg.mcp.servers);
        message = "programs.magpie.mcp.servers: stdio servers require `command` and http servers require `url`.";
      }
      {
        assertion = !(cfg.mcp.servers ? magpie);
        message = "programs.magpie.mcp.servers must not contain a server named \"magpie\" (collides with MCP Hub).";
      }
      {
        assertion = lib.all builtins.isAttrs (lib.attrValues cfg.plugins);
        message = "programs.magpie.plugins values must be attribute sets of plugin options.";
      }
      {
        assertion = lib.all validSetId (builtins.attrNames cfg.instructions.sets);
        message = "programs.magpie.instructions.sets names must be valid filenames without / \\ : * ? \" < > | or leading/trailing spaces or dots.";
      }
      {
        assertion = lib.all (s: instructionSetSources s == 1) (lib.attrValues cfg.instructions.sets);
        message = "programs.magpie.instructions.sets.<name>: set exactly one of `text`, `source`, or `file`.";
      }
    ];

    home.packages = lib.optional (cfg.package != null) cfg.package;

    home.activation.magpie = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${lib.escapeShellArgs configureArgs}
    '';
  };
}
