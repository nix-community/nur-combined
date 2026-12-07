<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)"
      srcset="https://raw.githubusercontent.com/x71c9/dogma/HEAD/.github/logo-dark.svg">
    <source media="(prefers-color-scheme: light)"
      srcset="https://raw.githubusercontent.com/x71c9/dogma/HEAD/.github/logo-light.svg">
    <img alt="Dogma logo" width="160"
      src="https://raw.githubusercontent.com/x71c9/dogma/HEAD/.github/logo-light.svg">
  </picture>
</div>

# dogma

Dogma bridges secrets from vault backends and infrastructure outputs into sops-encrypted files, then deploys them to your machines. It also comes with a set of tools — pre-credentialed shells, environment variable exports, and more — to make the whole workflow seamless.

https://github.com/user-attachments/assets/c59f7e2c-bf4f-46a0-bbe8-b866700b9c47

> Crate: `dogma-rust` — Binary: `dogma`

## Quick start

```yaml
# dogma.yml
name: myproject
env: [dev, prod]
admin:
  - gpg: 3246EC6F403D8F3403E34A90BCDABC277B1ED8AB

vault:
  hcloud-token:
    pass: myproject/{env}/hcloud-token
  stripe-webhook-secret:
    pass: myproject/{env}/stripe-webhook-secret

infra:
  credentials:
    TF_VAR_hcloud_token:
      from: vault
      ref: hcloud-token

machines:
  backend:
    hostname: myproject-{env}
    ip: { from: infra, unit: hetzner, output: server_ip }
    secrets: [backend]

secrets:
  backend:
    stripe_webhook_secret: { from: vault, ref: stripe-webhook-secret }
    server_ip: { from: infra, unit: hetzner, output: server_ip }
```

`dogma infra apply prod hetzner`\
Runs `tofu apply` on the `hetzner` unit with vault credentials injected.

`dogma deploy prod --new`\
Encrypts secrets with sops, deploys every machine with `nixos-rebuild` and tags the release.

`dogma shell prod`\
Opens a shell with all `prod` secrets loaded as environment variables.

`dogma env prod`\
Prints `export` lines for all `prod` secrets.

## Install

### NUR

```bash
nix-env -iA nur.repos.x71c9.dogma
```

### AUR

```bash
yay -S dogma          # or dogma-bin for the prebuilt binary
```

### Homebrew

```bash
brew install x71c9/x71c9/dogma
```

### Rust

```bash
cargo install dogma-rust
```

NUR, AUR and Homebrew packages include shell completions; for cargo see [Shell completion](#shell-completion).

### Vault backend

Set `DOGMA_VAULT` per developer in `.bashrc` or per project in `shell.nix`:

```bash
export DOGMA_VAULT=pass           # or: envvar (default). More backends in the future
```

## Shell completion

**Bash** — add to `~/.bashrc`:
```bash
source <(dogma completions bash)
```

**Zsh** — add to `~/.zshrc`:
```bash
source <(dogma completions zsh)
```

**Fish** — install once:
```bash
dogma completions fish > ~/.config/fish/completions/dogma.fish
```

`<env>` is completed from `dogma.yml`. `<unit>` is completed from subdirectories of `infra.path`. `<pipeline>` is completed from pipeline names in `dogma.yml`.

## Commands

### `dogma credentials <env>`

Prints `export VAR='value'` for all `infra.credentials`. Eval to load.

```bash
eval $(dogma credentials dev)
```

---

### `dogma env <env>`

Prints `export GROUP_FIELD='value'` for every secret, uppercased.

```bash
eval $(dogma env dev)
# → export BACKEND_API_KEY='...'
# → export BACKEND_SERVER_IP='...'
```

---

### `dogma output <env> [unit] [key]`

Reads from `.dogma/cache/<env>.json`.

```bash
dogma output dev                        # full JSON
dogma output dev hetzner                # one unit
dogma output dev hetzner server_ip      # raw value
```

---

### `dogma shell <env>`

Spawns a new shell with all secrets loaded as environment variables (same as `dogma env`). Prompt shows `[dogma-<env> HH:MM:SS]`. Exit to return.

```bash
dogma shell dev
```

---

### `dogma infra auth <env>`

Spawns a shell with `infra.credentials` loaded. Prompt shows `[dogma-<env> HH:MM:SS]`. Exit to return.

```bash
dogma infra auth dev
```

---

### `dogma infra apply <env> <unit>`

Runs: normalize → validate → dirty-tree commit → `tofu init` → `tofu apply` → output cache → push of the current branch and force-push of the moving tag `infra-applied/<env>/<unit>` to every remote. Credentials injected as env vars. Uncommitted changes, untracked files included, are committed before tofu runs (`-m <msg>` sets the message, otherwise a prompt): an apply aborted at the approval prompt keeps that commit. A branch that cannot be pushed (detached HEAD, rejected push) only produces a warning; the tag is still pushed. With `git.push: false` in `dogma.yml` the tag is moved locally and nothing is pushed.

```bash
dogma infra apply dev hetzner
dogma infra apply dev hetzner --migrate-state
dogma infra apply dev hetzner -- -target=module.server   # extra tofu args after --
```

---

### `dogma infra destroy <env> <unit>`

Same as `apply` but runs `tofu destroy` (extra tofu args after `--` too).

---

### `dogma infra run <env> <unit> <tofu args…>`

Runs: normalize → validate → `tofu init` → `tofu <args…>` in the unit directory, with the credentials injected (including `TF_ENCRYPTION`, see [State encryption](#state-encryption)). The env's tfvars file reaches the command through `TF_CLI_ARGS=-var-file=…`, which tofu inserts right after the subcommand. Commands that reject variables (`fmt`, `version`, `login`, `logout`, `metadata`) get no tfvars. Exit status of tofu is reported as the error.

`apply`, `destroy` and `init` are refused: their dogma wrappers also commit the dirty tree, push the branch and move the `infra-applied` tag, cache outputs and configure the backend.

```bash
dogma infra run dev hetzner plan
dogma infra run dev hetzner state list
dogma infra run dev hetzner state show module.server.hcloud_server.this
dogma infra run dev hetzner import hcloud_firewall.web 123456
dogma infra run dev hetzner force-unlock <lock-id>
```

---

### `dogma infra init <env> <unit>`

Runs: normalize → validate → `tofu init`. Always re-runs init, bypassing the already-initialized check that `apply`/`destroy` use. Escape hatch when the local `.terraform/` is out of sync in a way the check can't detect (deleted plugin cache, manual edits).

```bash
dogma infra init dev hetzner
dogma infra init dev hetzner --upgrade
```

---

### `dogma deploy <env> [pipeline]`

Full deploy pipeline. Always deploys to all hosts, in the order they are declared in `dogma.yml` unless `depends-on` constrains them. When no pipelines are declared in `dogma.yml`, an implicit nixos pipeline is used. When exactly one pipeline is declared, `[pipeline]` may be omitted; with several declared it is required.

A pipeline whose `env` attribute is set can also be run by name alone: `dogma deploy <pipeline>`. The single argument is resolved against declared env and pipeline names; a name that matches both is an error and requires the explicit two-argument form.

```bash
dogma deploy dev --new                         # new CalVer version, full pipeline
dogma deploy dev --latest                      # promote latest deploy/* tag
dogma deploy dev --version deploy/v26.06.0001  # promote specific tag
dogma deploy dev                               # interactive: pick from tag list
dogma deploy dev backend --new                 # named pipeline 'backend'
dogma deploy publish-prod --new                # pipeline with env attribute set
```

**`--new` pipeline:**

| Step | Action |
|------|--------|
| 0 | Dep check: `ssh-keyscan`, `ssh-to-age`, `sops`, `nixos-rebuild` |
| 1 | Normalize + validate `dogma.yml` |
| 2 | Dirty tree check — commit or abort |
| 3 | Pre-deploy hooks |
| 4 | Infra cache refresh (all envs) |
| 5 | Generate `.sops.yaml` from SSH host keys |
| 6 | Encrypt secrets with sops, commit |
| 7 | `nixos-rebuild switch` per host, in dependency order |
| 8 | Git tags + push of the branch and tags (skipped with `git.push: false`) |
| 9 | Post-deploy hooks |

**Flags:**

| Flag | Description |
|------|-------------|
| `--new` | Create new CalVer version, run full pipeline |
| `--latest` | Promote latest `deploy/*` tag (no hooks) |
| `--version <tag>` | Promote specific tag (no hooks) |
| `--skip-infra` | Use existing infra cache |
| `--refetch` | Clear all caches and re-fetch |
| `-m <msg>` | Commit message for dirty tree (only with `--new`) |

**Git:** every push goes to every remote. `--new` pushes the current branch, the version tag and the `deployed-<env>-…` tag; a promotion commits nothing and pushes only the `deployed-<env>-…` tag. With `git.push: false` in `dogma.yml` the commits and tags are created locally and nothing is pushed; promotions then find only the tags present in the local repository.

---

### `--time`

Global flag. Prints elapsed ms to stderr after any command.

```bash
dogma --time deploy dev --new
```

## dogma.yml reference

```yaml
name: myproject             # used in auto-derived vault paths

env:                        # list of environments
  - dev
  - prod

admin:                      # age/gpg/ssh keys for sops encryption
  - gpg: <fingerprint>
  - age: age1...
  - ssh: ~/.ssh/id_ed25519.pub

infra:
  cli: tofu                 # or: terraform (default: tofu)
  path: ./infra             # default: ./infra
  credentials:
    STATIC_VAR: value       # injected as-is into tofu
    SECRET_VAR:
      from: vault
      ref: <vault-key>
  state_encryption:         # optional: encrypt state + plan files (see below)
    passphrase:             # must be from: vault (min. 16 characters)
      from: vault
      ref: <vault-key>
    migrate: false          # true: read existing plaintext states once (default: false)

vault:
  <key>:
    pass: path/{env}/key    # {env} substituted per environment
    envvar: MY_VAR          # flat string or per-env map; auto-derived if omitted

machines:
  <name>:
    hostname: host-{env}    # {env} substituted; or per-env map
    user: deployer          # default: root
    ip: "1.2.3.4"           # static IP
    ip:                     # or from infra output
      from: infra
      unit: <unit>
      output: <output-key>
    secrets:                # secret groups to encrypt for this machine
      - <group>
    deployer: nixos-rebuild # default; only option currently, more in the future
    depends-on:             # deploy after these machines; a bare name
      - <name>              # is also accepted

secrets:
  <group>:
    <field>:
      from: vault
      ref: <vault-key>
    <field>:
      from: infra
      unit: <unit>
      output: <output-key>

nix:
  path: ./nix               # default: ./nix
  secrets: ./nix/secrets    # default: ./nix/secrets
  sops: ./nix/.sops.yaml    # default: ./nix/.sops.yaml

deploy:
  strategy: nixos-rebuild   # default; only option currently, more in the future

git:
  push: true                # default; false = commits and tags stay local, nothing
                            # is pushed by deploy or infra apply

hooks:                      # for the implicit default pipeline — only valid
  post-deploy:              # when no pipeline: block is declared below
    - ./custom/notify-slack.sh

pipeline:                   # named pipelines (dogma deploy <env> [pipeline])
  - name: backend
    type: nixos             # nixos | custom (default: custom)
    env: dev                # optional fixed env — enables `dogma deploy backend`
    version_prefix: deploy  # default: deploy → tags deploy/v26.06.0001
    version_scheme: calver  # calver (default) | semver | custom
    version_script: ./custom/next-version.sh  # required when version_scheme: custom
    deployed_prefix: deployed  # default: deployed → tags deployed-<env>-v26.06.0001
    hooks:                  # only two hook names: pre-deploy, post-deploy
      pre-deploy:
        - ./custom/bump-version.sh
      post-deploy:
        - ./custom/notify-slack.sh
  - name: publish
    type: custom            # requires command; {env} {version} {pipeline} substituted
    command: ./scripts/publish.sh {env} {version}
```

## State encryption

With `infra.state_encryption`, dogma adds a generated `TF_ENCRYPTION` to the infra credentials. That variable configures OpenTofu state encryption (OpenTofu ≥ 1.7): a `pbkdf2` key provider over the passphrase and an `aes_gcm` method, applied to state and plan files. Every tofu invocation of dogma receives it: `infra init|apply|destroy`, `output` and the infra outputs read by `deploy`/`env`. `credentials` and `infra auth` export it too. The generated configuration sets `enforced = true`, so tofu refuses to read or write unencrypted data. Losing the passphrase makes the states unreadable.

Enabling it on existing plaintext states:

1. Set `migrate: true`. This adds an `unencrypted` fallback and drops `enforced`, which forbids the fallback.
2. `dogma infra apply <env> <unit>` for every unit and env. Even a run without changes writes the state back encrypted.
3. Remove `migrate`. A successful `dogma infra run <env> <unit> state list` per unit confirms the state is encrypted: without the fallback, tofu fails on a plaintext state ("encountered unencrypted payload").

Older versions of the state objects stay in plaintext in a versioned bucket. Deleting them is a separate manual step.

`terraform` (`cli: terraform`) does not support state encryption.

## Vault backends

Set `DOGMA_VAULT` per developer — not in `dogma.yml`.

| Backend | `DOGMA_VAULT` | How it resolves |
|---------|---------------|-----------------|
| `envvar` | (default) | Reads `$VAR` from process env. Var name from `vault.<key>.envvar.<env>`, auto-derived as `UPPER_SNAKE` if omitted |
| `pass` | `pass` | Calls `pass <path>`. Path from `vault.<key>.pass.<env>`, auto-derived as `<name>/<env>/<key>` if omitted |

More backends in the future.

## Hooks

Declared per pipeline under `pipeline[].hooks`. When no `pipeline:` block is declared, a top-level `hooks:` block applies to the implicit default pipeline instead; if pipelines are declared, a top-level `hooks:` block is ignored with a warning. Exactly two hook names exist (kebab-case):

- `pre-deploy` — runs only on `--new` deploys (promotions via `--latest`/`--version` skip it). Tracked file changes made by the hooks are folded into the deploy commit.
- `post-deploy` — runs after a successful deploy.

Each entry is a path to an executable script, relative to the repo root, optionally with arguments. `{env}`, `{version}`, and `{pipeline}` placeholders are substituted before running. Unknown hook names are ignored with a warning at normalize time.

Both hooks receive:

| Variable | Example | Notes |
|----------|---------|-------|
| `DOGMA_VERSION` | `deploy/v26.06.0001` | Version tag |
| `DOGMA_ENV` | `dev` | Target environment |
| `DOGMA_PIPELINE` | `backend` | Pipeline name |

```bash
#!/usr/bin/env bash
# custom/bump-version.sh — write version into package.json
version="${DOGMA_VERSION#deploy/}"
jq --arg v "$version" '.version = $v' backend/package.json > tmp && mv tmp backend/package.json
```

## Deploy ordering

A nixos pipeline deploys every machine in `dogma.yml`, one at a time, in the order they are declared. `depends-on` makes that order explicit where it matters:

```yaml
machines:
  backend:
    hostname: myproject-{env}-backend
    depends-on: [database]    # or the shorthand: depends-on: database
  database:
    hostname: myproject-{env}-database
```

Here `database` deploys first even though `backend` is written above it. Machines that no dependency constrains keep their declared order, so adding `depends-on` to one machine never reshuffles the rest.

`depends-on` orders deploys; it does not check service health. Dogma waits for a dependency's `nixos-rebuild switch` to complete successfully before starting a dependent machine, but does not verify that the services on it are accepting connections. A failing `nixos-rebuild` aborts the pipeline before any dependent machine is touched, and before tags are pushed.

Naming an undeclared machine, depending on itself, or forming a cycle are all validation errors, reported before anything is deployed.

## Generated files

Add to `.gitignore`:

```
.dogma/dogma-expanded.yml
.dogma/cache/
.dogma/age-keys/
```

| File | Purpose |
|------|---------|
| `.dogma/dogma-expanded.yml` | Normalized config with all defaults filled in |
| `.dogma/cache/<env>.json` | Cached infra outputs |
| `.dogma/age-keys/<host>.pub` | Cached SSH→age host keys |

## Runtime dependencies

The binary runs on any Linux with no runtime deps. External tools are checked lazily — only when the command that needs them actually runs.

| Tool | Required by |
|------|-------------|
| `pass` | `DOGMA_VAULT=pass` |
| `tofu` / `terraform` | `infra apply`, `infra destroy`, `deploy` |
| `ssh-keyscan` | `deploy --new` |
| `ssh-to-age` | `deploy --new` |
| `sops` | `deploy --new` |
| `nixos-rebuild` | `deploy` (nixos-rebuild strategy) |

---

### Credits

Logo credits [https://www.jacopotripodi.com/](https://www.jacopotripodi.com/)
