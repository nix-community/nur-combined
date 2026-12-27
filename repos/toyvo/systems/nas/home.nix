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
    ../../modules/home/users/chloe.nix
    ../../modules/home/users/root.nix
    ../../modules/home/users/agent.nix
    inputs.plasma-manager.homeModules.plasma-manager
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    inputs.secretspec.homeModules.default
  ];
  nixpkgs = {
    overlays = [
      inputs.nixpkgs-esp-dev.overlays.default
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
      (import ../../overlays/python-metadata-check-fix.nix)
    ];
    config = {
      allowUnfree = true;
      allowBroken = true;
    };
  };

  # Home Manager SecretSpec for toyvo ONLY (mirrors Protectli): same
  # Proton Pass vault and imperative-PAT pattern as the system module.
  # This file is sharedModules for every HM user on nas (toyvo, chloe,
  # root, agent) — enabling unguarded here made ALL FOUR users run the
  # toyvo-manifest refresh and fail activation. The shared toyvo profile
  # prefers these paths when enabled (see modules/home/users/toyvo.nix
  # secretPath); sops stays as fallback.
  services.secretspec = lib.mkIf (config.home.username == "toyvo") {
    enable = true;
    manifest = pkgs.writeText "nas-toyvo-secretspec.toml" (builtins.readFile ./toyvo-secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
  };

  # Lazy PAT re-login for toyvo (mirrors the system ExecStartPre hook):
  # imperative per-user PAT at ~/.local/state/protonpass/proton-pass-pat.
  # Default pass-cli session is used as-is. Runs before the upstream
  # `secretspec` activation entry that performs the refresh.
  home.activation.secretspec-protonpass-login = lib.mkIf (config.home.username == "toyvo") (
    lib.hm.dag.entryBefore [ "secretspec" ] ''
      pass_cli=${pkgs.proton-pass-cli}/bin/pass-cli
      # pass-cli refuses to use a session dir accessible by group/others;
      # activation umask creates it 0755, so normalize before any check.
      run mkdir -p "$HOME/.local/share/proton-pass-cli/.session"
      run chmod 700 "$HOME/.local/share/proton-pass-cli/.session"
      if ! run $pass_cli info >/dev/null 2>&1; then
        echo "secretspec HM: pass-cli session missing/expired, re-logging in with PAT" >&2
        pat_file="$HOME/.local/state/protonpass/proton-pass-pat"
        if [ -f "$pat_file" ]; then
          IFS= read -r PROTON_PASS_PERSONAL_ACCESS_TOKEN < "$pat_file"
          export PROTON_PASS_PERSONAL_ACCESS_TOKEN
          run $pass_cli logout --force >/dev/null 2>&1 || true
          run $pass_cli login || echo "secretspec HM: WARNING pass-cli login failed; refresh may fail" >&2
        else
          echo "secretspec HM: WARNING $pat_file missing; refresh will fail" >&2
        fi
      fi
    ''
  );
}
