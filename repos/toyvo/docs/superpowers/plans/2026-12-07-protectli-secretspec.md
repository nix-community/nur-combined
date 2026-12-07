# Protectli secretspec pilot Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Serve Protectli's single secret (`k3s-token`) from Proton Pass via `services.secretspec` instead of sops-nix.

**Architecture:** Add a Proton Pass provider + `K3S_TOKEN` to the value-free root `secretspec.toml`, then wire Protectli's NixOS config to `inputs.secretspec.nixosModules.default` and point `nixcfg.k3s.tokenFile` at the runtime path. sops stays defined on Protectli during the pilot for instant rollback.

**Tech Stack:** NixOS modules, secretspec PR #569 (`inputs.secretspec` via tack), Proton Pass (`protonpass://`, `pass-cli` via `pkgs.proton-pass-cli`), k3s agent join.

**Spec:** `docs/superpowers/specs/2026-12-07-protectli-secretspec-design.md`

## Global Constraints

- secretspec input stays pinned to `pull/569/head` via tack (do not move it to `main` in this plan).
- `secretspec.toml` must remain value-free — names, descriptions, providers only, never secret values.
- Secret key must be `K3S_TOKEN` (underscore); `k3s-token` with a hyphen fails the module's key assertion.
- Protectli is tmpfs root — refresh must survive reboot (`useSystemdActivation = true`), and `/var/lib/secretspec` needs persistence if the pilot keeps the encrypted cache.
- No changes to `secrets.yaml`, `.sops.yaml`, `setup-sops`, other hosts, HM/darwin modules, or k8s `secretspec.toml` files in this plan.

## Review Focus

- Headless `pass-cli` root session missing on Protectli → refresh fails at boot; expect a clear error naming the login step, not a silent empty token.
- Wrong vault name or title template → `K3S_TOKEN` resolves as missing; expect refresh to abort (required=true) rather than write an empty file.
- `tokenFile` pointing at a store path or placeholder instead of the `/run/secretspec` runtime path → k3s would read a stale/missing token; expect `tokenFile == config.services.secretspec.secrets.K3S_TOKEN.path`.
- `pass-cli` version drift breaking resolution → expect the pinned `proton-pass-cli` in `extraPackages` to be the binary on refresh `PATH`.
- sops fallback removed too early → expect `sops.secrets."k3s-token"` to still exist until the pilot is proven, so rollback is one line.

---

### Task 1: Manifest provider + K3S_TOKEN

**Files:**

- Modify: `secretspec.toml`
- Test: parse with `python3 -c "import tomllib..."` (no Nix build needed)

**Interfaces:**

- Consumes: existing `[project]` / `[profiles.default]` conventions (UPPER_SNAKE keys with `{ description = ... }`).

- Produces: `[providers] team = "protonpass://secretspec"` alias; `K3S_TOKEN = { description, providers = ["team"] }` under `[profiles.default]` for Task 2 to read.

- [ ] **Step 1: Add `[providers]` alias and `K3S_TOKEN` entry in `secretspec.toml`**

  In `secretspec.toml`, after the `[project]` block and before `[profiles.default]`, add exactly:

  ```toml
  [providers]
  team = "protonpass://secretspec"
  ```

  And inside `[profiles.default]` (alphabetical position, near the other keys) add exactly:

  ```toml
  K3S_TOKEN = { description = "Shared k3s cluster join token (Protectli agent pilot)", providers = ["team"] }
  ```

  No values, no credentials, no other keys touched.

- [ ] **Step 2: Verify the manifest parses and stays value-free**

  Run: `python3 -c "import tomllib; d=tomllib.load(open('secretspec.toml','rb')); print(d['providers']); print(d['profiles']['default']['K3S_TOKEN'])"`
  Expected: `{'team': 'protonpass://secretspec'}` and `{'description': '...', 'providers': ['team']}` with no secret value fields.

- [ ] **Step 3: Commit**

  ```bash
  git add secretspec.toml docs/superpowers/specs/2026-12-07-protectli-secretspec-design.md
  git commit -m "feat(secretspec): add protonpass provider and K3S_TOKEN for Protectli pilot"
  ```

### Task 2: Protectli NixOS wiring (dual-source, secretspec live)

**Files:**

- Modify: `systems/Protectli/configuration.nix`

**Interfaces:**

- Consumes: `inputs.secretspec.nixosModules.default` (tack pin, exposes `services.secretspec`); `pkgs.proton-pass-cli` from nixpkgs; `config.services.secretspec.secrets.K3S_TOKEN.path`; Task 1's manifest at `./../../secretspec.toml` relative to this file (repo root `secretspec.toml`).

- Produces: `nixcfg.k3s.tokenFile` → secretspec runtime path; sops `k3s-token` retained as rollback.

- [ ] **Step 1: Import the secretspec NixOS module alongside sops**

  In `systems/Protectli/configuration.nix` `imports`, add `inputs.secretspec.nixosModules.default` next to the existing `inputs.sops-nix.nixosModules.sops` line. Do not remove the sops import.

- [ ] **Step 2: Enable `services.secretspec` and repoint `tokenFile`**

  Set (exact option names from PR #569 `nix/options.nix` + `nix/nixos.nix`):

  ```nix
  services.secretspec = {
    enable = true;
    manifest = ../../secretspec.toml;
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
    useSystemdActivation = true;
  };
  ```

  `manifest` must be a `lib.types.path` — use the path literal `../../secretspec.toml`, not a string. `pkgs` is already in scope (module args include `pkgs` via `system.nix` → `unstablePkgs`? confirm the actual `pkgs` name in scope; use whichever package set the file already uses for system packages). Change only the token line:

  ```nix
  tokenFile = config.services.secretspec.secrets.K3S_TOKEN.path;
  ```

  Keep `sops.secrets."k3s-token" = { };` and `sops.useSystemdActivation = true;` untouched.

  Persist the sealed credentials + cache across tmpfs-root reboots by adding `/var/lib/secretspec` to the existing `preservation.preserveAt."/persistent".directories` list (same block that already persists `/var/lib/rancher`, `/var/lib/kea`, `/var/lib/netbird-wt0`). Without this, `nixos link` must be re-run after every reboot.

- [ ] **Step 3: Verify evaluation (no full host build)**

  Run: `nix eval .#nixosConfigurations.Protectli.config.services.secretspec.secrets.K3S_TOKEN.path --no-update-lock-file`
  Expected: `"/run/secretspec/current/secrets/K3S_TOKEN"`
  Run: `nix eval .#nixosConfigurations.Protectli.config.nixcfg.k3s.tokenFile --no-update-lock-file`
  Expected: same `/run/secretspec/...` path (not `/run/secrets/...`, not a store path).
  Run: `nix eval .#nixosConfigurations.Protectli.config.services.secretspec.manifest --no-update-lock-file`
  Expected: a `/nix/store/...-secretspec.toml` path (value-free copy in store).

- [ ] **Step 4: Commit**

  ```bash
  git add systems/Protectli/configuration.nix
  git commit -m "feat(protectli): provision k3s-token via secretspec protonpass"
  ```

### Task 3: Manual host bootstrap + join proof (on Protectli)

**Files:** none (runbook on the host itself).

**Interfaces:**

- Consumes: Task 1 vault/item naming (`secretspec` vault, `nixcfg/default/K3S_TOKEN` note); Task 2 module (`secretspec nixos link|refresh|exec`, `extraPackages` PATH).

- [ ] **Step 1: Create the vault item from today's sops value**

  On any logged-in machine: `sops -d --extract '["k3s-token"]' secrets.yaml` (copy value, never commit it), then in Proton Pass create vault `secretspec` if missing and a note titled `nixcfg/default/K3S_TOKEN` holding the value. Expected: `pass-cli item view --vault-name secretspec --item-title 'nixcfg/default/K3S_TOKEN'` prints the token.

- [ ] **Step 2: Log in and seal provider credentials on Protectli**

  Run on Protectli: `pass-cli login` (or `pass-cli login --pat "$PROTON_PASS_PAT"` headless), then `sudo secretspec nixos link` from `~/nixcfg`. Expected: prompts once, seals under `/var/lib/secretspec/credentials`, no secret on the command line.

- [ ] **Step 3: Switch, refresh, reboot, prove join**

  Run: `sudo nixos-rebuild switch --flake .#Protectli`, then `sudo secretspec nixos refresh` and `cat /run/secretspec/current/secrets/K3S_TOKEN` (value matches step 1). Reboot, then verify: `systemctl status secretspec.service`, `cat /run/secretspec/current/secrets/K3S_TOKEN`, `systemctl status k3s-agent` / `journalctl -u k3s-agent | tail`. Expected: token present after reboot without manual login; agent joined `https://10.1.0.3:6443`. Rollback if red: revert `tokenFile` to `config.sops.secrets."k3s-token".path` and switch again.
