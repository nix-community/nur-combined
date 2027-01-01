# Shared lazy Proton Pass re-login for system (systemd) SecretSpec
# services. PAT sessions expire after 2h, so check validity on every
# refresh and only re-login when expired. The PAT is an imperative
# per-machine file at /var/lib/secretspec/proton-pass-pat (0600 root),
# same pattern as the age key — never in sops/git/store.
#
# The login is retried: at boot and during `switch-to-configuration`,
# network/DNS may not be back yet (on the router a switch restarts
# Technitium, the local resolver — the 2026-12-31 switch left
# `secretspec.service` failed with "error resolving destination" from
# a single-attempt login). 12 attempts x 5s mirrors the HM hook
# (`nixcfg.secretspecHM.loginAttempts`, modules/home/secretspec.nix).
#
# Warn-and-continue: a failed login exits 0 so the refresh can still
# fall back to the encrypted cache.
{
  pkgs,
  attempts ? 12,
  retryDelaySeconds ? 5,
  patFile ? "/var/lib/secretspec/proton-pass-pat",
}:
pkgs.writeShellScript "secretspec-protonpass-login" ''
  pass_cli=${pkgs.proton-pass-cli}/bin/pass-cli
  if $pass_cli info >/dev/null 2>&1; then
    exit 0
  fi
  echo "secretspec: pass-cli session missing/expired, re-logging in with PAT" >&2
  pat_file=${patFile}
  if [ ! -f "$pat_file" ]; then
    echo "secretspec: WARNING $pat_file missing; refresh will fall back to encrypted cache" >&2
    exit 0
  fi
  IFS= read -r PROTON_PASS_PERSONAL_ACCESS_TOKEN < "$pat_file"
  export PROTON_PASS_PERSONAL_ACCESS_TOKEN
  logged_in=""
  for attempt in $(seq 1 ${toString attempts}); do
    $pass_cli logout --force >/dev/null 2>&1 || true
    if $pass_cli login && $pass_cli info >/dev/null 2>&1; then
      logged_in=1
      break
    fi
    if [ "$attempt" -lt ${toString attempts} ]; then
      echo "secretspec: pass-cli login attempt $attempt/${toString attempts} failed; retrying in ${toString retryDelaySeconds}s" >&2
      sleep ${toString retryDelaySeconds}
    fi
  done
  [ -n "$logged_in" ] || echo "secretspec: WARNING pass-cli login failed after ${toString attempts} attempts; refresh will fall back to encrypted cache" >&2
''
