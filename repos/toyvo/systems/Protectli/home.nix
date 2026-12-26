{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ../../modules/home/users/toyvo.nix
    inputs.plasma-manager.homeModules.plasma-manager
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    inputs.secretspec.homeModules.default
  ];
  # knot.toyvo.dev: off-LAN fallback to the nas's NetBird IP (with
  # HostKeyAlias) is defined in modules/home/users/toyvo.nix — the
  # LAN router-relay probe fails here and the fallback takes over.
  nixpkgs = {
    overlays = [
      inputs.nixpkgs-esp-dev.overlays.default
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
    ];
    config = {
      allowUnfree = true;
      allowBroken = true;
    };
  };

  # Home Manager SecretSpec pilot for toyvo: same Proton Pass vault and
  # same imperative-PAT pattern as the system module, but per-user. The
  # shared toyvo profile prefers these paths when enabled (see
  # modules/home/users/toyvo.nix secretPath); sops stays as fallback.
  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "protectli-toyvo-secretspec.toml" (
      builtins.readFile ./toyvo-secretspec.toml
    );
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
  };

  # Lazy PAT re-login for toyvo, mirroring the system ExecStartPre hook:
  # imperative per-user PAT at ~/.local/state/protonpass/proton-pass-pat
  # (0600, preserved across tmpfs reboots). Runs before the upstream
  # `secretspec` activation entry that performs the refresh.
  #
  # Use the fs key provider + explicit session dir (as the system
  # services do): this headless host has no gnome-keyring, and the
  # default kernel-keyring storage is inaccessible from some contexts
  # ("Couldn't access platform storage: AccessDenied"). The exports
  # carry into the upstream `secretspec` activation entry of the same
  # activation run. Login is retried: at boot, HM activation races
  # network/DNS readiness, and a single failed PAT login aborts the
  # whole refresh (2026-12-24: DNS resolution failure left
  # ~/.local/state/secretspec-keys empty and broke git/jj signing).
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
