# Home Manager SecretSpec wiring shared by every host: enables the
# upstream module with the toyvo manifest, plus a lazy PAT re-login
# activation hook (imperative per-user PAT at
# ~/.local/state/protonpass/proton-pass-pat, 0600) that runs before the
# upstream `secretspec` activation entry.
#
# Hosts import this module and set `nixcfg.secretspecHM.enable = true;`
# (plus the options below where needed). The manifest defaults to the
# shared toyvo manifest next to this file; hosts with a dedicated
# manifest (e.g. the work Mac) override `manifest`.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.nixcfg.secretspecHM;
  active =
    cfg.enable && (cfg.onlyForUsername == null || config.home.username == cfg.onlyForUsername);
in
{
  imports = [ inputs.secretspec.homeModules.default ];

  options.nixcfg.secretspecHM = {
    enable = lib.mkEnableOption "HM SecretSpec for this user (toyvo manifest by default)";

    manifest = lib.mkOption {
      type = lib.types.path;
      default = ./toyvo-secretspec.toml;
      description = "SecretSpec manifest file to load.";
    };

    useFsKeyProvider = lib.mkEnableOption ''
      the fs key provider + explicit pass-cli session dir. Needed on
      headless hosts with no gnome-keyring, where the default
      kernel-keyring storage is inaccessible from the HM activation
      context. The exports carry into the upstream `secretspec`
      activation entry of the same run
    '';

    loginAttempts = lib.mkOption {
      type = lib.types.addCheck lib.types.int (x: x >= 1);
      default = 1;
      description = ''
        How many times to retry the PAT login. At boot, HM activation
        races network/DNS readiness, so hosts that activate early
        should retry (each attempt waits 5s).
      '';
    };

    onlyForUsername = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Only enable when the HM user's name matches. For hosts whose
        home.nix is sharedModules across several users, so the
        toyvo-manifest refresh doesn't run (and fail) for the others.
      '';
    };
  };

  config = lib.mkIf active {
    services.secretspec = {
      enable = true;
      manifest = pkgs.writeText (baseNameOf (toString cfg.manifest)) (
        builtins.readFile cfg.manifest
      );
      profile = "default";
      buildFeatures = [ "cli" ];
      extraPackages = [ pkgs.proton-pass-cli ];
    };

    home.activation.secretspec-protonpass-login = lib.hm.dag.entryBefore [ "secretspec" ] ''
      pass_cli=${pkgs.proton-pass-cli}/bin/pass-cli
      ${lib.optionalString cfg.useFsKeyProvider ''
        export PROTON_PASS_KEY_PROVIDER=fs
        export PROTON_PASS_SESSION_DIR="$HOME/.local/share/proton-pass-cli/.session"
      ''}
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
      ${lib.optionalString (cfg.loginAttempts > 1) ''
          logged_in=""
          for attempt in $(seq 1 ${toString cfg.loginAttempts}); do
            if run $pass_cli login; then
              logged_in=1
              break
            fi
            echo "secretspec HM: pass-cli login attempt $attempt failed; retrying in 5s" >&2
            sleep 5
          done
          [ -n "$logged_in" ] || echo "secretspec HM: WARNING pass-cli login failed after retries; refresh may fail" >&2
      ''}
      ${lib.optionalString (cfg.loginAttempts == 1) ''
          run $pass_cli login || echo "secretspec HM: WARNING pass-cli login failed; refresh may fail" >&2
      ''}
        else
          echo "secretspec HM: WARNING $pat_file missing; refresh will fail" >&2
        fi
      fi
    '';
  };
}
