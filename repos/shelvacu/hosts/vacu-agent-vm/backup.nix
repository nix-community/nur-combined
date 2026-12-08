{
  config,
  lib,
  pkgs,
  vacuModules,
  ...
}:
let
  home = config.users.users.agent.home;
  snapshot = "/run/auto-borg-memory";
in
{
  imports = [ vacuModules.borg-backup ];

  vacu.backup = {
    repoPath = "vacu-agent-vm-memory";
    keyName = "agent-memory-borg-key";
    paths = [ "${snapshot}/home" ];
  };

  systemd.services.auto-borg = {
    serviceConfig = {
      ProtectHome = lib.mkForce "tmpfs";
      BindReadOnlyPaths = [
        "${home}/.codex"
        "${home}/.claude/projects"
      ];
      ReadOnlyPaths = [ config.vacu.backup.keyPath ];
      RuntimeDirectory = "auto-borg-memory";
      RuntimeDirectoryMode = "0700";
    };

    preStart = ''
      set -euo pipefail
      shopt -s nullglob
      home=${lib.escapeShellArg home}
      target="$RUNTIME_DIRECTORY$home"
      mkdir -p "$target/.codex" "$target/.claude/projects"

      for db in "$home"/.codex/memories_*.sqlite; do
        ${lib.getExe pkgs.sqlite} -readonly -bail -cmd '.timeout 10000' \
          "$db" ".backup '$target/.codex/''${db##*/}'"
      done
      if [[ -d "$home/.codex/memories" ]]; then
        cp -a --no-preserve=ownership,mode -- "$home/.codex/memories" "$target/.codex/"
      fi

      for memory in "$home"/.claude/projects/*/memory; do
        project="$(basename "$(dirname "$memory")")"
        mkdir -p "$target/.claude/projects/$project"
        cp -a --no-preserve=ownership,mode -- "$memory" "$target/.claude/projects/$project/"
      done
    '';
  };
}
