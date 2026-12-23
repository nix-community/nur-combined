{
  config,
  pkgs,
  lib,
  ...
}:
let
  paths = [
    "${config.home.homeDirectory}/Documents"
    "${config.home.homeDirectory}/Downloads"
    "${config.home.homeDirectory}/Desktop"
    "${config.home.homeDirectory}/finance"
  ];
in
{
  options.dots.restic.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Enable the restic dotfiles module.";
  };

  config = lib.mkIf config.dots.restic.enable {
    sops.secrets = {
      restic-repository-password = {
        sopsFile = ../../../../secrets/services.yaml;
        key = "restic/repository_password";
      };
      restic-b2-credentials = {
        sopsFile = ../../../../secrets/services.yaml;
        key = "restic/b2_credentials";
      };
    };
    services.restic.enable = true;
    services.restic.backups.laptop = {
      repository = "b2:avyrestic:laptop";
      passwordFile = config.sops.secrets.restic-repository-password.path;
      environmentFile = config.sops.secrets.restic-b2-credentials.path;
    };

    # services.restic's paths/timerConfig/pruneOpts options are Linux-only
    # (home-manager marks them readOnly on Darwin, see modules/services/restic.nix
    # upstream), so scheduling on macOS is done via launchd directly, sourcing the
    # same repository/password/env config the module wires up above.
    launchd.agents.restic-laptop-backup = {
      enable = true;
      config = {
        ProgramArguments = [
          "${pkgs.writeShellScript "restic-laptop-backup" ''
            set -euo pipefail
            export RESTIC_REPOSITORY=b2:avyrestic:laptop
            export RESTIC_PASSWORD_FILE=${config.sops.secrets.restic-repository-password.path}
            set -a
            source ${config.sops.secrets.restic-b2-credentials.path}
            set +a
            restic=${pkgs.restic}/bin/restic
            jq=${pkgs.jq}/bin/jq
            canary=${config.home.homeDirectory}/Documents/.restic-backup-canary
            if [[ ! -e "$canary" ]]; then
              printf 'Restic Documents backup canary\n' > "$canary"
            fi

            # Do not hide repository access failures by treating them as an uninitialized repo.
            if ! "$restic" snapshots >/dev/null; then
              echo 'ERROR: cannot access the restic repository; refusing to back up or prune' >&2
              exit 1
            fi
            previous_count=$("$restic" snapshots --json | "$jq" -r '[.[] | select(.summary.total_files_processed != null)] | if length == 0 then 0 else max_by(.time).summary.total_files_processed end')

            # Restic exit code 3 means a snapshot was created but some files were unreadable.
            # Log its errors and stop before retention can delete older, complete snapshots.
            if output=$("$restic" backup ${builtins.concatStringsSep " " paths} --exclude-caches --one-file-system --json 2>&1); then
              printf '%s\n' "$output"
            else
              status=$?
              printf '%s\nERROR: backup failed (exit %s); retention skipped\n' "$output" "$status" >&2
              exit "$status"
            fi
            snapshot=$(printf '%s\n' "$output" | "$jq" -r 'select(.message_type == "summary") | .snapshot_id' | tail -n 1)
            count=$(printf '%s\n' "$output" | "$jq" -r 'select(.message_type == "summary") | .total_files_processed' | tail -n 1)
            if [[ -z "$snapshot" || -z "$count" || "$count" == null ]]; then
              echo 'ERROR: backup summary missing; retention skipped' >&2
              exit 1
            fi
            if ! "$restic" dump "$snapshot" "$canary" >/dev/null; then
              echo 'ERROR: Documents canary missing from new snapshot; retention skipped' >&2
              exit 1
            fi
            if (( previous_count > 0 && count * 2 < previous_count )); then
              echo "ERROR: backed up only $count files (previously $previous_count); retention skipped" >&2
              exit 1
            fi
            # Retention is paused until the historical incomplete snapshots have
            # been audited. Do not delete potentially recoverable older backups.
            echo "Verified snapshot $snapshot ($count files); automatic pruning is paused"
          ''}"
        ];
        StartCalendarInterval = [
          {
            Hour = 3;
            Minute = 30;
          }
        ];
        StandardOutPath = "${config.home.homeDirectory}/Library/Logs/restic-laptop-backup.log";
        StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/restic-laptop-backup.log";
      };
    };
  };
}
