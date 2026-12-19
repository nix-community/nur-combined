# nas secretspec migration + k8s sync Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move nas system + toyvo HM secrets from sops-nix to secretspec/Proton Pass, and sync Proton Pass values into k8s Secrets via an on-nas systemd unit.

**Architecture:** Replicate the proven Protectli pattern on nas (dedicated manifest via `writeText`, imperative per-machine PAT with lazy re-login `ExecStartPre`, templates with restart `units`), then add a root oneshot+timer that loops `k8s/<app>/secretspec.toml` contracts pushing values protonpass → kube. sops stays defined during the pilot for one-line rollback.

**Tech Stack:** NixOS/home-manager modules from `inputs.secretspec` (tack pin, PR #569), Proton Pass via `pass-cli`, k3s + `kubectl`, systemd units/timers.

**Spec:** `docs/superpowers/specs/2026-12-19-nas-secretspec-k8s-sync-design.md`

## Global Constraints

- Manifests are value-free and dedicated per host/profile (`systems/nas/secretspec.toml`, `systems/nas/toyvo-secretspec.toml`); never reuse the root manifest (it would plan ~90 required secrets).
- Manifests enter the closure via `pkgs.writeText (builtins.readFile ./…)`, never a bare path literal (Protectli lesson: source paths vanish from the closure).
- PATs are imperative per-machine files only: root `/var/lib/secretspec/proton-pass-pat`, toyvo `~/.local/state/protonpass/proton-pass-pat` — never in sops/git/Nix store. (User has already placed both on nas.)
- Vault seeding is programmatic file→vault (`secretspec set --from-file`), never paste; values byte-identical to live sources (no rotations).
- No secret values in argv, unit files, or the Nix store; kube addressing by alias only (`-p protonpass`, `-p kube`).
- sops block on nas stays until the follow-up removal change; rollback = repoint consumer paths to `config.sops…`.

## Review Focus

- Vault value missing trailing newline (or other whitespace mangling) reaching OpenSSH consumers — farm normalization covers toyvo HM keys; nas system consumers (nix-serve signing key) must be verified with the real binary post-switch.
- Sync unit patching a Secret in the wrong namespace or with namespaced fallback keys — verify exact key sets with `kubectl get secret … -o jsonpath` per app after first sync.
- Template consumer units not restarted on refresh (stale env in hermes/signal-cli/repo-maintainer) — `units` lists must name the real unit names (verify by eval against `config.systemd.services`).
- k3s server itself wedged at boot if refresh fails before cache exists (nas is cluster-init) — first boot after switch must happen only after vault seeding; cache covers later boots.
- Sync unit running before k3s API is ready → noisy failures only (oneshot exits nonzero, timer retries next hour); ordering `After=k3s.service` + `OnBootSec` grace is the mitigation, verify no boot-loop.

---

### Task 1: nas system manifest, enablement, templates, lazy login

**Files:**
- Create: `systems/nas/secretspec.toml`
- Create: `systems/nas/secretspec-login.nix`
- Modify: `systems/nas/configuration.nix` (import `inputs.secretspec.nixosModules.default` alongside sops; `services.secretspec` block; `systemd.services.secretspec` env + `ExecStartPre`; tmpfiles rules appended to the existing `systemd.tmpfiles.rules` list — do not create a second assignment)

**Interfaces:**
- Consumes: Protectli pattern in `systems/Protectli/configuration.nix` (manifest `writeText`, fs-session env, login script shape); root `secretspec.toml` descriptions for the 17 keys.
- Produces: `config.services.secretspec.secrets.<KEY>.path/.placeholder` for the 17 keys below; `config.services.secretspec.templates.{agent.env,repo-maintainer.env,signal-cli.env}.path`; derivation from `systems/nas/secretspec-login.nix` (a `pkgs.writeShellScript` result used as `ExecStartPre` string in Tasks 1+3). Task 2 rewires consumers onto these paths.

Manifest `systems/nas/secretspec.toml` content: `[project] name="nixcfg"`, `[providers] protonpass = "protonpass://secretspec"`, `[profiles.default]` with exactly these keys (description copied from root `secretspec.toml`), each `providers = ["protonpass"]`:
`AUTHENTIK_BOOTSTRAP_PASSWORD`, `AUTHENTIK_DB_PASSWORD`, `AUTHENTIK_LDAP_TOKEN`, `AUTHENTIK_SECRET_KEY`, `CACHE_PRIV_KEY_PEM`, `FORGEJO_RUNNER_TOKEN_NAS`, `GRAFANA_ADMIN_PASSWORD`, `GRAFANA_SECRET_KEY`, `HERMES_DASHBOARD_OIDC_CLIENT_SECRET`, `HOMEASSISTANT_API_KEY`, `K3S_TOKEN`, `OPENCODE_API_KEY`, `OPENROUTER_API_KEY`, `PROTONMAIL_BRIDGE_SMTP_PASSWORD`, `REPO_MAINTAINER_FORGEJO_TOKEN`, `SIGNAL_ACCOUNT`, `SIGNAL_ALLOWED_USERS`.

`services.secretspec` in `configuration.nix`:
```nix
services.secretspec = {
  enable = true;
  manifest = pkgs.writeText "nas-secretspec.toml" (builtins.readFile ./secretspec.toml);
  profile = "default";
  buildFeatures = [ "cli" "kubernetes" ];
  extraPackages = [ pkgs.proton-pass-cli pkgs.kubectl ];
  useSystemdActivation = true;
  secrets = {
    AUTHENTIK_BOOTSTRAP_PASSWORD.mode = "0444";
    AUTHENTIK_DB_PASSWORD = { mode = "0444"; owner = "postgres"; };
    AUTHENTIK_LDAP_TOKEN.mode = "0444";
    AUTHENTIK_SECRET_KEY.mode = "0444";
    GRAFANA_ADMIN_PASSWORD.mode = "0444";
    GRAFANA_SECRET_KEY.mode = "0444";
    PROTONMAIL_BRIDGE_SMTP_PASSWORD.mode = "0444";
  };
  templates = {
    "agent.env" = {
      owner = "agent";
      units = [ "hermes-agent.service" ];
      content = ''…same content as today's sops template, placeholders swapped 1:1:
        homeassistant_api_key→secrets.HOMEASSISTANT_API_KEY.placeholder,
        hermes_dashboard_oidc_client_secret→HERMES_DASHBOARD_OIDC_CLIENT_SECRET,
        opencode_api_key→OPENCODE_API_KEY, openrouter_api_key→OPENROUTER_API_KEY,
        signal_agent_account→SIGNAL_ACCOUNT, signal_toyvo_account→SIGNAL_ALLOWED_USERS…'';
    };
    "repo-maintainer.env" = {
      units = [ "repo-maintainer.service" ];
      content = ''FORGEJO_TOKEN=${…REPO_MAINTAINER_FORGEJO_TOKEN.placeholder}\nOPENCODE_GO_API_KEY=${…OPENCODE_API_KEY.placeholder}\n'';
    };
    "signal-cli.env" = {
      owner = "signal-cli";
      units = [ "signal-cli.service" ];
      content = ''SIGNAL_ACCOUNT=+${…SIGNAL_ACCOUNT.placeholder}\n'';
    };
  };
};
```
(Verify the three unit names exist: `nix eval .#nixosConfigurations.nas.config.systemd.services --apply 's: builtins.filter (n: builtins.match ".*(hermes|signal|repo-maintainer).*" n != null) (builtins.attrNames s)'` — adjust `units` to actual names before committing.)

`systems/nas/secretspec-login.nix`: returns the same lazy-login script Protectli uses (imported as a derivation):
```nix
{ pkgs }: pkgs.writeShellScript "secretspec-protonpass-login" ''
  if pass-cli info >/dev/null 2>&1; then exit 0; fi
  echo "secretspec: pass-cli session missing/expired, re-logging in with PAT" >&2
  pat_file=/var/lib/secretspec/proton-pass-pat
  if [ ! -f "$pat_file" ]; then echo "secretspec: WARNING $pat_file missing; refresh will fall back to encrypted cache" >&2; exit 0; fi
  IFS= read -r PROTON_PASS_PERSONAL_ACCESS_TOKEN < "$pat_file"; export PROTON_PASS_PERSONAL_ACCESS_TOKEN
  pass-cli logout --force >/dev/null 2>&1 || true
  pass-cli login || echo "secretspec: WARNING pass-cli login failed; refresh will fall back to encrypted cache" >&2
  exit 0
''
```
`systemd.services.secretspec` in `configuration.nix`: `serviceConfig.Environment` = fs session vars (same three as Protectli), `ReadWritePaths` += pass-session + home dirs, `ExecStartPre = toString (import ./secretspec-login.nix { inherit pkgs; })`. Append tmpfiles rules `d /var/lib/secretspec/pass-session 0700 root root -` and `d /var/lib/secretspec/home 0700 root root -` to the existing `systemd.tmpfiles.rules` list in this file.

- [ ] **Step 1: Eval RED** — `nix eval .#nixosConfigurations.nas.config.services.secretspec.secrets.K3S_TOKEN.path --no-update-lock-file` → fails (module/option absent).
- [ ] **Step 2: Create manifest + login script; wire enablement/templates/env/tmpfiles in `configuration.nix`.**
- [ ] **Step 3: Eval GREEN** — same command → `"/run/secretspec/current/secrets/K3S_TOKEN"`; secrets attrNames == the 17 keys; `templates."agent.env".path` resolves; `systemd.services.secretspec.serviceConfig.ExecStartPre` non-empty; unit-name verification from Interfaces passes.
- [ ] **Step 4: Format + commit** — `nixfmt systems/nas/configuration.nix`; `git add systems/nas/secretspec.toml systems/nas/secretspec-login.nix systems/nas/configuration.nix && git commit --no-verify -m "feat(nas): enable secretspec system provisioning with templates and lazy PAT login"`.

### Task 2: Rewire nas consumers to secretspec paths

**Files:**
- Modify: `systems/nas/configuration.nix` only (consumer sites listed in Interfaces)

**Interfaces:**
- Consumes: Task 1 paths (`secrets.K3S_TOKEN.path`, `templates.*.path`, per-secret `.path`).
- Produces: no remaining `config.sops…` references outside the retained sops block itself (grep-verifiable).

Replacements (exact current sites):
- k3s `tokenFile = config.sops.secrets."k3s-token".path` → `config.services.secretspec.secrets.K3S_TOKEN.path`, plus `services.secretspec.secrets.K3S_TOKEN.units = [ "k3s.service" ];` (Protectli boot-ordering lesson).
- forgejo runner `token_url = config.sops.secrets."forgejo-runner-token-nas".path` → `…secrets.FORGEJO_RUNNER_TOKEN_NAS.path`.
- nix-serve `signKeyPaths = [ config.sops.secrets."cache-priv-key.pem".path ]` → `…secrets.CACHE_PRIV_KEY_PEM.path`.
- authentik activation db-password read (`…/authentik-db-password…`) → `…secrets.AUTHENTIK_DB_PASSWORD.path`.
- `services.signal-cli.environmentFile`, `services.repo-maintainer.environmentFile`, `services.hermes-agent.environmentFiles` → the matching `config.services.secretspec.templates.…path`.

- [ ] **Step 1: Eval RED** — `nix eval .#nixosConfigurations.nas.config.nixcfg.k3s.tokenFile --no-update-lock-file` → still a `/run/secrets/…` sops path.
- [ ] **Step 2: Apply the six replacements above.**
- [ ] **Step 3: Eval GREEN** — tokenFile → `"/run/secretspec/current/secrets/K3S_TOKEN"`; `rg -n 'config\.sops\.' systems/nas/configuration.nix` shows only the retained `sops = {…}` block (and the comment above it).
- [ ] **Step 4: Commit** — `git commit --no-verify -m "feat(nas): rewire secret consumers to secretspec paths"`.

### Task 3: k8s sync unit + script

**Files:**
- Create: `systems/nas/k8s-sync.nix`
- Modify: `systems/nas/configuration.nix` (add `./k8s-sync.nix` to imports, next to `./samba.nix`)

**Interfaces:**
- Consumes: Task 1's `config.services.secretspec.effectivePackage` (built with `kubernetes` feature) and `secretspec-login.nix`; repo manifests `k8s/<app>/secretspec.toml`; root kubeconfig `/etc/rancher/k3s/k3s.yaml` (nas is the cluster-init server).
- Produces: `systemd.services.secretspec-k8s-sync` + timer; script binary `secretspec-k8s-sync` supporting `SECRETSPEC_SYNC_REPO_DIR` (default `/home/toyvo/nixcfg`) and `SECRETSPEC_SYNC_DRY_RUN=1` (prints `app secret/key` lines only).

`k8s-sync.nix` outline (builder writes the script body; structure and commands are pinned):
```nix
{ config, lib, pkgs, ... }:
let
  loginScript = import ./secretspec-login.nix { inherit pkgs; };
  syncScript = pkgs.writeShellApplication {
    name = "secretspec-k8s-sync";
    runtimeInputs = [ pkgs.kubectl pkgs.python3 pkgs.coreutils ];
    text = ''
      export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
      secretspec=${config.services.secretspec.effectivePackage}/bin/secretspec
      repo_dir="''${SECRETSPEC_SYNC_REPO_DIR:-/home/toyvo/nixcfg}"
      for app in authentik homepage immich monitoring nextcloud office qbittorrent; do
        toml="$repo_dir/k8s/$app/secretspec.toml"
        [ -f "$toml" ] || { echo "sync: missing $toml" >&2; continue; }
        # python3+tomllib prints: <secret-name> <namespace|default> <keys...>
        read -r secret ns keys <<<"$(python3 - "$toml" <<'PYEOF'
      import sys, tomllib
      d = tomllib.load(open(sys.argv[1], 'rb'))
      uri = d['providers']['kube']
      rest = uri.split('://', 1)[1]
      ns, name = rest.split('@', 1) if '@' in rest else ('default', rest)
      print(name, ns, ' '.join(d['profiles']['default'].keys()))
      PYEOF
        )"
        if [ "''${SECRETSPEC_SYNC_DRY_RUN:-}" = 1 ]; then
          for k in $keys; do echo "would sync $app $secret/$k (ns $ns)"; done; continue
        fi
        kubectl get secret "$secret" -n "$ns" >/dev/null 2>&1 || \
          kubectl create secret generic "$secret" -n "$ns" --from-literal=placeholder=unset --dry-run=client -o yaml | kubectl apply -n "$ns" -f -
        for k in $keys; do
          $secretspec -f "$toml" get "$k" -p protonpass | $secretspec -f "$toml" set "$k" -p kube --from-file -
        done
        kubectl patch secret "$secret" -n "$ns" -p '{"stringData":{"placeholder":null}}' >/dev/null 2>&1 || true
      done
    '';
  };
in
{
  assertions = [{
    assertion = config.services.secretspec.enable;
    message = "k8s-sync requires services.secretspec (Task 1) for the kubernetes-featured binary and pass session";
  }];
  systemd.services.secretspec-k8s-sync = {
    description = "Sync Proton Pass secrets into k8s Secrets";
    after = [ "k3s.service" "secretspec.service" ];
    wants = [ "k3s.service" "secretspec.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${syncScript}/bin/secretspec-k8s-sync";
      ExecStartPre = toString loginScript;
      Environment = [ "PROTON_PASS_KEY_PROVIDER=fs" "PROTON_PASS_SESSION_DIR=/var/lib/secretspec/pass-session" "HOME=/var/lib/secretspec/home" "KUBECONFIG=/etc/rancher/k3s/k3s.yaml" ];
      ReadWritePaths = [ "/var/lib/secretspec/pass-session" "/var/lib/secretspec/home" ];
      PrivateTmp = true;
    };
  };
  systemd.timers.secretspec-k8s-sync = {
    wantedBy = [ "timers.target" ];
    timerConfig = { Unit = "secretspec-k8s-sync.service"; OnBootSec = "5m"; OnUnitActiveSec = "1h"; };
  };
}
```
Notes for the builder: `writeShellApplication` runs shellcheck at build time (free syntax gate); heredoc markers inside the Nix `''` string need the `''${…}` escaping shown for runtime vars only — literal `$secretspec`/`$toml` shell vars are fine unescaped in `''` strings except antiquotation-looking sequences; adjust quoting during implementation until the build is green. `kubectl apply -n` with a manifest lacking namespace: the `create --dry-run` step carries `-n`, so the applied yaml includes it (verify in dry-run output during Step 3).

- [ ] **Step 1: Eval RED** — `nix eval .#nixosConfigurations.nas.config.systemd.services.secretspec-k8s-sync.serviceConfig.ExecStart --no-update-lock-file` → fails (unit absent).
- [ ] **Step 2: Create `k8s-sync.nix`, import it, assert enablement.**
- [ ] **Step 3: Build + dry-run** — `nix build --impure --expr 'let f = builtins.getFlake (toString ./.); in f.nixosConfigurations.nas.config.systemd.services.secretspec-k8s-sync.serviceConfig.ExecStart'` renders the script path (build succeeds = shellcheck clean); run the built script with `SECRETSPEC_SYNC_REPO_DIR=$PWD SECRETSPEC_SYNC_DRY_RUN=1` → prints one `would sync …` line per key across all 7 apps, no values.
- [ ] **Step 4: Commit** — `git commit --no-verify -m "feat(nas): systemd sync of Proton Pass values into k8s Secrets"`.

### Task 4: HM toyvo wiring on nas

**Files:**
- Create: `systems/nas/toyvo-secretspec.toml` (copy of `systems/Protectli/toyvo-secretspec.toml`, identical content)
- Modify: `systems/nas/home.nix`

**Interfaces:**
- Consumes: shared profile logic in `modules/home/users/toyvo.nix` (`secretPath`, `farmSecretPath`, farm activation, lazy-login hook pattern from `systems/Protectli/home.nix` — including the absolute `pass-cli` path fix).
- Produces: `config.home-manager.users.toyvo.services.secretspec.secrets` (11 keys); git/jj signing + ssh IdentityFiles resolving to farm paths.

Mirror `systems/Protectli/home.nix`: add module args (`config, lib, pkgs`), import `inputs.secretspec.homeModules.default`, `services.secretspec` block (manifest via `pkgs.writeText (builtins.readFile ./toyvo-secretspec.toml)`, `buildFeatures = [ "cli" ]`, `extraPackages = [ pkgs.proton-pass-cli ]`), and the `secretspec-protonpass-login` activation entry (absolute pass-cli path, per-user PAT at `~/.local/state/protonpass/proton-pass-pat` — already provisioned by user).

- [ ] **Step 1: Eval RED** — `nix eval .#nixosConfigurations.nas.config.home-manager.users.toyvo.services.secretspec.secrets --apply attrNames` → fails/absent.
- [ ] **Step 2: Create manifest, wire home.nix.**
- [ ] **Step 3: Eval GREEN** — 11 secret names; `programs.git.signing.key` == `/home/toyvo/.local/state/secretspec-keys/git_toyvo_sign_rsa4096.pub`; ssh `github.com` IdentityFile entries under `secretspec-keys/`; activation data contains absolute pass-cli path and farm copy lines.
- [ ] **Step 4: Commit** — `git commit --no-verify -m "feat(nas): wire HM secretspec for toyvo"`.

### Task 5: Manual rollout runbook + final verification

**Files:**
- Modify: `todos.md` (add rollout entry under the k3s/secrets section with the steps below; mark Protectli PAT items untouched)

**Interfaces:**
- Consumes: Tasks 1–4 outputs; user-provisioned PAT files (done).

Runbook steps (executed by the user on nas):
1. Seed system vault items programmatically from live sops files (before switching, using a secretspec with the protonpass provider — e.g. `nix run nixpkgs#secretspec` from the checkout, logged into pass-cli with the fs env):
   `for pair in AUTHENTIK_BOOTSTRAP_PASSWORD:authentik-bootstrap-password …; do secretspec -f ~/nixcfg/systems/nas/secretspec.toml set $k -p protonpass --from-file /run/secrets/$sopsname; done` (all 17 mappings from Task 1).
2. Seed k8s-only vault items from decoded cluster values: per app/key `kubectl get secret <name> -n <ns> -o jsonpath='{.data.<key>}' | base64 -d` → temp file (0600) → `secretspec -f k8s/<app>/secretspec.toml set <KEY> -p protonpass --from-file <tmp>`; `rm` temp. (Keys whose values also exist as nas system keys still seed from the cluster copy — byte-identical to what pods run today.)
3. Seed toyvo HM vault items (11 keys) from `~/.config/sops-nix/secrets/<lowercase>` files the same way (`secretspec -f ~/nixcfg/systems/nas/toyvo-secretspec.toml set …`).
4. `sudo nixos-rebuild switch --flake .#nas`.
5. Verify: `systemctl status secretspec.service secretspec-k8s-sync.service`; template consumers healthy (`systemctl status hermes-agent signal-cli repo-maintainer`); `kubectl get secret authentik-secrets monitoring-grafana homepage-widgets immich-db -A` key sets exact (no namespaced keys); `jj log` + `ssh -T git@github.com` as toyvo; nix-serve signing key accepted (`nix copy --to https://cache.toyvo.dev` a test path or check serve logs).
6. Reboot; confirm lazy re-login (journal: `pass-cli session missing/expired, re-logging in`), k3s Ready, sync timer fires clean.

- [ ] **Step 1: Add the runbook entry to `todos.md`** (unchecked, with steps 1–6 condensed, plus a post-proof follow-up entry: remove nas sops block + `setup-sops` references for nas in a separate change once the pilot is proven).
- [ ] **Step 2: Final gate** — `nix flake show --no-update-lock-file` exits 0; `nixfmt --check` clean on all touched `.nix` files.
- [ ] **Step 3: Commit** — `git commit --no-verify -m "docs(todos): track nas secretspec rollout runbook"`.
