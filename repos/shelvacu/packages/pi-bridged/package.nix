{
  lib,
  writeShellScriptBin,
  symlinkJoin,
  pi-coding-agent,
  pi-claude-bridge,
  pi-codex-bridge,
}:
let
  pi = lib.getExe pi-coding-agent;
  wrapper = writeShellScriptBin "pi" ''
    # resumed sessions would otherwise stop at "belongs to another account" after paper-claude-switch swaps
    export CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG="''${CLAUDE_CODE_DISABLE_ACCOUNT_DIALOG-1}"
    # -e before a subcommand turns it into a prompt
    case "''${1-}" in
      install | remove | uninstall | update | list | config | auth | mcp) exec ${pi} "$@" ;;
    esac
    exec ${pi} \
      -e ${pi-claude-bridge}/lib/node_modules/pi-claude-bridge \
      -e ${pi-codex-bridge} \
      "$@"
  '';
in
symlinkJoin {
  pname = "pi-bridged";
  inherit (pi-coding-agent) version;
  paths = [
    wrapper
    pi-coding-agent
  ];
  passthru = { inherit pi-claude-bridge pi-codex-bridge; };
  meta = pi-coding-agent.meta // {
    mainProgram = "pi";
  };
}
