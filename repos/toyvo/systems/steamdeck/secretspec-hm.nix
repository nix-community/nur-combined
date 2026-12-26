# Home Manager SecretSpec for toyvo (mirrors Protectli/nas): shared
# toyvo profile prefers these paths when enabled; sops stays fallback
# during the pilot.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [ inputs.secretspec.homeModules.default ];

  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "steamdeck-toyvo-secretspec.toml" (
      builtins.readFile ./toyvo-secretspec.toml
    );
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
  };

  # Lazy PAT re-login for toyvo: imperative per-user PAT at
  # ~/.local/state/protonpass/proton-pass-pat (0600). Runs before the
  # upstream `secretspec` activation entry.
  #
  # Use the fs key provider + explicit session dir (as Protectli's HM
  # hook does): in the home-manager-toyvo.service context there is no
  # gnome-keyring and the default kernel-keyring storage is inaccessible
  # ("Error in personal access token login flow" on this host,
  # 2026-12-24). The exports carry into the upstream `secretspec`
  # activation entry of the same run. Login is retried: at boot, HM
  # activation races network/DNS readiness (Protectli lesson).
  home.activation.secretspec-protonpass-login = lib.hm.dag.entryBefore [ "secretspec" ] ''
    pass_cli=${pkgs.proton-pass-cli}/bin/pass-cli
    export PROTON_PASS_KEY_PROVIDER=fs
    export PROTON_PASS_SESSION_DIR="$HOME/.local/share/proton-pass-cli/.session"
    # pass-cli refuses a session dir accessible by group/others (activation
    # umask creates it 0755), so normalize before any check.
    run mkdir -p "$HOME/.local/share/proton-pass-cli/.session"
    run chmod 700 "$HOME/.local/share/proton-pass-cli/.session"
    if ! run $pass_cli info >/dev/null 2>&1; then
      echo "secretspec HM: pass-cli session missing/expired, re-logging in with PAT" >&2
      pat_file="$HOME/.local/state/protonpass/proton-pass-pat"
      if [ -f "$pat_file" ]; then
        IFS= read -r PROTON_PASS_PERSONAL_ACCESS_TOKEN < "$pat_file"
        export PROTON_PASS_PERSONAL_ACCESS_TOKEN
        run $pass_cli logout --force >/dev/null 2>&1 || true
        logged_in=""
        for attempt in $(seq 1 12); do
          if run $pass_cli login; then
            logged_in=1
            break
          fi
          echo "secretspec HM: pass-cli login attempt $attempt failed; retrying in 5s" >&2
          sleep 5
        done
        [ -n "$logged_in" ] || echo "secretspec HM: WARNING pass-cli login failed after retries; refresh may fail" >&2
      else
        echo "secretspec HM: WARNING $pat_file missing; refresh will fail" >&2
      fi
    fi
  '';
}
