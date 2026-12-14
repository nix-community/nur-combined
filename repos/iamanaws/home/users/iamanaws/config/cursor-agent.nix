{
  config,
  hostConfig,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # The agent follows XDG_CONFIG_HOME on Linux and uses ~/.cursor otherwise
  file =
    if pkgs.stdenv.hostPlatform.isLinux && config.xdg.enable then
      "${config.xdg.configHome}/cursor/cli-config.json"
    else
      "${config.home.homeDirectory}/.cursor/cli-config.json";

  settings = {
    # No Cursor trailer on commits, no Cursor footer on pull requests
    attribution = {
      attributeCommitsToAgent = false;
      attributePRsToAgent = false;
    };
  };

  # Fields the agent requires in a new file
  defaults = {
    version = 1;
    editor.vimMode = false;
    permissions = {
      allow = [ ];
      deny = [ ];
    };
  };

  staticSettings = (pkgs.formats.json { }).generate "cursor-agent-settings.json" settings;
  merge = lib.hm.generators.mkImpureConfigMerger {
    inherit pkgs staticSettings;
    path = file;
    format = "json";
    empty = builtins.toJSON defaults;
    jqOperation = "$dynamic * $static";
    mode = "0600";
    applyModeToExisting = true;
  };
in
lib.optionalAttrs hostConfig.isGraphical {
  home.packages = [ inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.cursor-agent ];

  # Cursor also writes login state here. Leave invalid or already-current files alone.
  home.activation.cursorAgentConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    (
      file=${lib.escapeShellArg file}
      if [[ -e "$file" ]]; then
        if [[ ! -f "$file" ]] || ! changed=$(${lib.getExe pkgs.jaq} -s --slurpfile settings ${staticSettings} '
          if length != 1 or (.[0] | type != "object") then error("expected one object")
          else .[0] != (.[0] * $settings[0]) end
        ' "$file" 2>/dev/null); then
          warnEcho "Skipping $file, expected a single JSON object"
          exit 0
        fi
        if [[ "$changed" == false && "$(${lib.getExe' pkgs.coreutils "stat"} -Lc %a "$file")" == 600 ]]; then
          exit 0
        fi
      fi
      ${merge}
    )
  '';
}
