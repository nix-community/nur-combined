# Shared lazy Proton Pass re-login for root services on nas.
#
# PAT sessions expire after 2h; check validity and only re-login when
# actually expired. The PAT is an imperative per-machine file at
# /var/lib/secretspec/proton-pass-pat (0600 root), same pattern as the
# age key — never in sops/git/store. Warn-and-continue: a failed login
# must not block refresh from falling back to the encrypted cache.
{ pkgs }:
pkgs.writeShellScript "secretspec-protonpass-login" ''
  if ${pkgs.proton-pass-cli}/bin/pass-cli info >/dev/null 2>&1; then
    exit 0
  fi
  echo "secretspec: pass-cli session missing/expired, re-logging in with PAT" >&2
  pat_file=/var/lib/secretspec/proton-pass-pat
  if [ ! -f "$pat_file" ]; then
    echo "secretspec: WARNING $pat_file missing; refresh will fall back to encrypted cache" >&2
    exit 0
  fi
  IFS= read -r PROTON_PASS_PERSONAL_ACCESS_TOKEN < "$pat_file"
  export PROTON_PASS_PERSONAL_ACCESS_TOKEN
  ${pkgs.proton-pass-cli}/bin/pass-cli logout --force >/dev/null 2>&1 || true
  ${pkgs.proton-pass-cli}/bin/pass-cli login || echo "secretspec: WARNING pass-cli login failed; refresh will fall back to encrypted cache" >&2
  exit 0
''
