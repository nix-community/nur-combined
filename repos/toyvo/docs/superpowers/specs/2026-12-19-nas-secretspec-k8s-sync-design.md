# nas secretspec migration + Proton Pass → k8s sync — design

- Intent: move nas system + toyvo HM secrets from sops-nix to secretspec/Proton Pass (same proven pattern as Protectli), and replace manual MacBook-side k8s secret seeding with an on-nas systemd sync unit that pushes Proton Pass values into cluster Secrets.
- Goals: (1) all 17 nas sops system secrets + 3 env templates served by `services.secretspec` (Proton Pass, imperative per-machine PAT, lazy re-login); (2) k8s Secrets for authentik, homepage, immich, monitoring, nextcloud, office, qbittorrent kept in sync from the vault by a boot+hourly oneshot on nas; (3) toyvo HM on nas dual-source via the existing `secretPath` profile logic; (4) byte-identical value carry-over — no rotations, no session churn.
- Non-goals: removing sops from nas in this step (retained as rollback until proven, then a follow-up removal); agent/chloe/root HM profiles on nas (stay sops); in-cluster ExternalSecrets/CSI; migrating `HF_TOKEN`/`OPENCODE_API_KEY`/`OPENROUTER_API_KEY` shell-template envs in the HM toyvo profile (still sops, as on Protectli).
- Constraints: value-free manifests only (dedicated per-host files, `writeText` so they sit in the closure); vault values must be seeded **byte-identical** from live sources first (sops files on nas / decoded cluster Secrets) — authentik `secret-key` rotation logs out every session, DB passwords must match existing databases; PAT sessions expire after 2h (lazy login hook + encrypted cache cover this); kube provider only patches existing Secrets (sync unit pre-creates skeletons); no secret values in argv, unit files, or the Nix store; k3s on nas is cluster-init server — failed refresh at boot must not wedge the node (cache fallback + sops rollback retained).
- Approaches considered:
  - k8s sync A (on-nas systemd unit, picked): piggybacks the root pass-cli fs session from the system migration; idempotent; runs unattended. Cost: nas root can write cluster secrets (already true via kubeconfig).
  - k8s sync B (formalized manual MacBook script): zero nas risk, but drift-by-forgetting remains. Rejected by user.
  - k8s sync C (ExternalSecrets/CSI sidecar): heaviest machinery, headless pass-cli fragility + 2h PAT expiry inside pods. Rejected.
  - Order: system migration → k8s sync unit → HM toyvo, in one design with sequential implementation phases; each phase independently rollback-able.

## Phase 1 — nas system secretspec

- Dedicated manifest `systems/nas/secretspec.toml` (project `nixcfg`, provider `protonpass://secretspec`) declaring only nas keys, mapped from today's sops names: `AUTHENTIK_BOOTSTRAP_PASSWORD` (mode 0444), `AUTHENTIK_DB_PASSWORD` (0444, owner postgres), `AUTHENTIK_LDAP_TOKEN` (0444), `AUTHENTIK_SECRET_KEY` (0444), `CACHE_PRIV_KEY_PEM`, `FORGEJO_RUNNER_TOKEN_NAS`, `GRAFANA_ADMIN_PASSWORD` (0444), `GRAFANA_SECRET_KEY` (0444), `HERMES_DASHBOARD_OIDC_CLIENT_SECRET`, `HOMEASSISTANT_API_KEY`, `K3S_TOKEN`, `OPENCODE_API_KEY`, `OPENROUTER_API_KEY`, `PROTONMAIL_BRIDGE_SMTP_PASSWORD` (0444), `REPO_MAINTAINER_FORGEJO_TOKEN`, `SIGNAL_ACCOUNT`, `SIGNAL_ALLOWED_USERS`.
- `services.secretspec` enabled in `systems/nas/configuration.nix` (manifest via `writeText`, `buildFeatures = ["cli" "kubernetes"]`, `extraPackages = [proton-pass-cli kubectl python3?]` — python3 only if the sync script needs toml parsing; prefer shell + `secretspec` listing via the manifest files themselves), `useSystemdActivation = true`, same fs-session env (`PROTON_PASS_KEY_PROVIDER=fs`, session dir + HOME under `/var/lib/secretspec`, tmpfiles dirs) and shared lazy-login `ExecStartPre` script (reads imperative PAT at `/var/lib/secretspec/proton-pass-pat`, warn-and-continue).
- Templates migrated 1:1 with placeholders: `agent.env` (owner `agent`), `repo-maintainer.env`, `signal-cli.env` (owner `signal-cli`), each with `units` naming its consumer service(s) so refresh restarts them on change.
- Consumers rewired to `config.services.secretspec…`: k3s `tokenFile` (`K3s_TOKEN.path`), forgejo runner `token_url`, nix-serve `signKeyPaths`, authentik activation db-password read, three `environmentFile(s)` template paths. `K3S_TOKEN.units = ["k3s.service"]` (same boot-ordering lesson as Protectli).
- sops block retained untouched during pilot (rollback = repoint paths). Kea/netbird-style UID pins: nas is not tmpfs-root, but check any dynamic-UUID state dirs touched by secret ownership (postgres-owned authentik db password is a file, not dir state).

## Phase 2 — k8s sync unit

- New systemd oneshot `secretspec-k8s-sync` (+ hourly timer, `OnBootSec=5m`, ordered `After/Wants=k3s.service secretspec.service`), running as root with the same fs pass-cli env and the same lazy-login `ExecStartPre` script (shared derivation), `KUBECONFIG=/etc/rancher/k3s/k3s.yaml`.
- For each app in `authentik homepage immich monitoring nextcloud office qbittorrent`: parse `k8s/<app>/secretspec.toml` (repo checkout on nas) for profile keys + kube secret name; ensure Secret exists (`kubectl create secret generic <name> --from-literal=placeholder=unset --dry-run=client -o yaml | kubectl apply -f -` skeleton, placeholder only); per key: `secretspec -f <toml> get <KEY> -p protonpass | secretspec -f <toml> set <KEY> -p kube --from-file -` (values via stdin only, alias-addressed providers per the hard requirement in each toml header).
- Scripting glue shipped as a repo script under `systems/nas/` (or `scripts/`) referenced by the unit's `ExecStart`, so it's reviewable and runnable by hand (`sudo …` dry-run prints app/key/secret names only, never values).
- Known limitation (accepted): patching a Secret does not restart pods; env/secret-consuming pods pick up new values on next natural restart. Sync logs counts only.
- Precondition (manual): seed vault items byte-identical from live sources — nas keys from `/run/secrets/*` sops files, k8s-only keys (`DB_PASSWORD`, `admin-password`, …) from `kubectl get secret <name> -o jsonpath` decoded — before first sync run, so the first sync is a no-op diff.

## Phase 3 — HM toyvo on nas

- `systems/nas/home.nix`: import `inputs.secretspec.homeModules.default`, enable with a nas-dedicated toyvo manifest (same 11 keys as Protectli's), imperative PAT at `~/.local/state/protonpass/proton-pass-pat`, same activation login hook. Shared profile `secretPath`/`farmSecretPath` logic applies unchanged (Protectli-proven); agent/chloe/root HM profiles untouched.
- nas is not tmpfs-root, so XDG state/session dirs persist naturally; no preservation changes expected (verify nas home layout during implementation).

## Manual steps left to the user

1. Seed vault items (system keys from nas sops files; k8s-only keys from decoded cluster Secrets) byte-identical.
2. Mint per-machine PATs (nas system + nas toyvo), install imperative PAT files (root `/var/lib/secretspec/proton-pass-pat`; toyvo `~/.local/state/protonpass/proton-pass-pat`).
3. Switch nas, prove: `secretspec.service` clean, template consumers restarted healthy, k3s node Ready, `kubectl get secret` keys/namespaces exact per app toml, reboot retains access (lazy re-login + cache).
4. After proof: follow-up change removes nas sops block + `setup-sops` references for nas (separate commit, not this design's implementation).

## Risks

- Vault value mangling (precedent: leading/trailing whitespace breaking OpenSSH keys) — seeding must be programmatic (file→vault), never paste; verify with `ssh-keygen -y` / service health checks post-switch.
- Authentik/grafana value mismatch → session/token churn or DB auth failure; mitigated by byte-identical seeding + verification against live cluster Secrets before first sync.
- Sync unit writing wrong keys (namespaced fallback) — mitigated by alias-only addressing and post-sync `kubectl get secret -o jsonpath` key-set verification in the runbook.
