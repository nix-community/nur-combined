# Tangled knot + spindle on the nas — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up a self-hosted Tangled knot (`knot.toyvo.dev`) and spindle (`spindle.toyvo.dev`) as native NixOS services on the nas, alongside the untouched Forgejo, reachable via the existing Traefik edge and public DNS.

**Architecture:** Add the Tangled flake as a tack-pinned input, import its `knot-rs` and `spindle` NixOS modules in `systems/nas/configuration.nix` with POOL state and secretspec-held keys, register both services in `homelab.nix` (edge routes + homepage fall out), and mirror the `git`/`cache` DNS/dyndns pattern plus a socat SSH relay in the router config. No k3s, no containers, no frontend.

**Tech Stack:** NixOS modules (`services.tangled.knot-rs`, `services.tangled.spindle` from `git+https://tangled.org/did:plc:j5hmlfdrwkvtxm7cjmu7j2is`), tack pinning (`.tack/pins.toml`), secretspec + Proton Pass, Traefik edge (`modules/nixos/k3s-edge.nix`), Technitium + cloudflare-dyndns on the router, socat relay.

**Spec:** `docs/superpowers/specs/2026-12-24-tangled-nas-design.md`

## Global Constraints

- Forgejo (`git.toyvo.dev`, port 3000) and `forgejo-runner` are not modified in any way.
- Knot repos are SHA-256: `settings.git.object_format = "sha256"` set explicitly (one-way door per repo).
- Knot SSH stays on 2222 (nas sshd owns 22; Tangled-client port-22 reshuffle is a follow-up, not this change).
- Public names are `knot.toyvo.dev` / `spindle.toyvo.dev` only — never `diekvoss.net` (hostname = `did:web:` identity, must be relay-crawlable).
- `forwardAuthGate = false` for both (ATProto auth is the gate; AGENTS.md public-exposure rules otherwise apply — knot/spindle admission both `closed`).
- No secret values in git or the nix store; keys only in the Proton Pass vault via secretspec, seeded programmatically from files (`secretspec set --from-file`), never pasted.
- Format with `nix fmt` before committing; validate with `nix flake show` and toplevel builds, not unit tests (repo has none).
- Version control is jj: describe per task, do **not** push or move `main` without explicit user request.

## Review Focus

- **Vault seeding order:** if `TANGLED_KNOT_MASTER_KEY` / `TANGLED_SPINDLE_KEY_PEM` are missing from Proton Pass when secretspec activation first runs on the nas, activation aborts and `/run/secrets` breaks host-wide (the 2026-12-10 forgejo-runner incident). Keys must be generated, backed up off-host, and seeded _before_ the first nas switch that references them (Task 6 runs before deploy, even though it's written last).
- **Knot loopback bind:** the module defaults `listen_addr` to `127.0.0.1:5555`; the Traefik edge dials `nas:5555` from the router, so a missed override = permanent 502 with a healthy-looking local knot. Task 3 pins `0.0.0.0:5555` and verifies the rendered config.
- **Public DNS gaps:** LAN Technitium records alone make everything work at home while relays/appview silently can't crawl `did:web:knot.toyvo.dev`. Both dyndns names (Task 4) and the AAAA/HTTPS LAN triplets are load-bearing.
- **Lost keys:** knot master key loss = all sealed repo keys unreadable, forever; spindle key loss = DID document key changes, trust resets. Off-host backup is a rollout step, not an afterthought (Task 6, tracked in `todos.md`).
- **SSH port confusion:** router sshd owns WAN 2222, nas sshd owns 22, Forgejo relay owns router-bound 22. The knot relay must be 2223→nas:2222; a typo here either breaks admin SSH reachability or misroutes git clones. Task 4 mirrors `git-ssh-relay` exactly and changes only the numbers.

## File Structure

- Modify: `.tack/pins.toml` (+ regenerated `.tack/pins.lock.json`) — tangled flake pin.
- Modify: `secretspec.toml` (root registry), `systems/nas/secretspec.toml` (nas manifest) — two new keys.
- Modify: `systems/nas/configuration.nix` — module imports, knot/spindle service blocks, secretspec secret modes + `knot.env` template, firewall 6555, spindle microVM image tmpfiles symlink.
- Modify: `homelab.nix` — `nas.services.knot` / `nas.services.spindle` registry entries (edge + homepage generated from these).
- Modify: `systems/router/configuration.nix` — Technitium A/AAAA/HTTPS records for knot/spindle, cloudflare-dyndns domain list, `knot-ssh-relay` socat unit, firewall 2223.
- Modify: `todos.md` — manual rollout steps + follow-ups (SSH port 22, repo migration, backups).
- Create (upstream-generated, not committed): knot state under `/mnt/POOL/tangled/knot`, vault key items.

---

### Task 1: Pin the tangled flake input

**Files:**

- Modify: `.tack/pins.toml`
- Modify: `.tack/pins.lock.json` (regenerated)

**Interfaces:**

- Consumes: nothing.

- Produces: `inputs.tangled` with `nixosModules.knot-rs`, `nixosModules.spindle`, `packages.x86_64-linux.spindle-nixos-image` — used by Tasks 3–4 via `specialArgs.inputs` already passed in `systems/nas/system.nix`.

- [ ] **Step 1: Add the pin**

In `.tack/pins.toml` under `[inputs]`, alongside the other pins:

```toml
tangled = { url = "git+https://tangled.org/did:plc:j5hmlfdrwkvtxm7cjmu7j2is" }
```

Its `nixpkgs` follows `nixos-unstable` via the existing `[all_follow]` — do not add `exclude_follow`.

- [ ] **Step 2: Regenerate the lock**

Run the repo's tack update for the new pin (devshell provides it: `tack update tangled`), or the documented equivalent if the CLI differs. Expected: `.tack/pins.lock.json` gains a `tangled` entry; no other pin changes version.

- [ ] **Step 3: Verify the input exposes the right modules**

```bash
nix eval --json --apply 'i: builtins.attrNames i.nixosModules' '.#nixosConfigurations.nas.inputs.tangled' 2>/dev/null || \
nix flake show --json 2>/dev/null | head -c 200
nix flake show >/dev/null && echo FLAKE_SHOW_OK
```

Expected: evaluation succeeds and `knot-rs`/`spindle` appear among the tangled module names. If `nix flake show` can't see the tack-derived input (tack inputs are injected, not declared in `flake.nix`), verify instead via the nas eval in Task 3 Step 3 — that's the authoritative check either way.

- [ ] **Step 4: Commit**

`jj describe -m "nas: pin tangled flake input (knot/spindle modules)"` including `.tack/pins.toml` + `.tack/pins.lock.json` + the spec doc.

---

### Task 2: Register the two secretspec keys

**Files:**

- Modify: `secretspec.toml` (root canonical registry)
- Modify: `systems/nas/secretspec.toml` (nas manifest)

**Interfaces:**

- Consumes: nothing.

- Produces: secret names `TANGLED_KNOT_MASTER_KEY` (bare base64 master key) and `TANGLED_SPINDLE_KEY_PEM` (EC P-256 PEM) — consumed by Task 3's nas config and seeded in Task 6.

- [ ] **Step 1: Add to root `secretspec.toml`**

Same shape as the neighbouring entries (e.g. `FORGEJO_RUNNER_TOKEN_NAS`):

```toml
TANGLED_KNOT_MASTER_KEY = { description = "Base64 master key sealing the nas knot's signing keys (knot.toyvo.dev); loss = knot signing keys unreadable" }
TANGLED_SPINDLE_KEY_PEM = { description = "EC P-256 signing key behind spindle.toyvo.dev's did:web document (PEM)" }
```

- [ ] **Step 2: Add to `systems/nas/secretspec.toml`**

```toml
TANGLED_KNOT_MASTER_KEY = { description = "Base64 master key sealing the nas knot's signing keys (knot.toyvo.dev); loss = knot signing keys unreadable", providers = ["protonpass"] }
TANGLED_SPINDLE_KEY_PEM = { description = "EC P-256 signing key behind spindle.toyvo.dev's did:web document (PEM)", providers = ["protonpass"] }
```

- [ ] **Step 3: Verify both manifests parse**

```bash
rg -n "TANGLED_" secretspec.toml systems/nas/secretspec.toml
```

Expected: exactly two hits per file (definition in each), matching the neighbouring key format. (Full validation happens on activation in Task 6; an unseeded key here is fine — nothing references them until Task 3, and Task 3 doesn't deploy until Task 6 seeds.)

- [ ] **Step 4: Commit**

`jj describe -m "secretspec: register tangled knot/spindle keys"`.

---

### Task 3: Knot + spindle services on the nas

**Files:**

- Modify: `systems/nas/configuration.nix`

**Interfaces:**

- Consumes: `inputs.tangled` (Task 1); secret names `TANGLED_KNOT_MASTER_KEY`, `TANGLED_SPINDLE_KEY_PEM` (Task 2).

- Produces: `services.tangled.knot-rs` / `services.tangled.spindle` enabled with the spec's settings; secretspec template `knot.env`; firewall 6555; spindle image symlink. Tasks 4–5 build on the rendered config.

- [ ] **Step 1: Import the tangled modules**

In the nas config's module imports (beside `inputs.secretspec.nixosModules.default`), add:

```nix
inputs.tangled.nixosModules.knot-rs
inputs.tangled.nixosModules.spindle
```

- [ ] **Step 2: Add the service blocks** (beside `services.forgejo` / `services.forgejo-runner`)

```nix
services.tangled.knot-rs = {
  enable = true;
  stateDir = "/mnt/POOL/tangled/knot";
  environmentFile = config.services.secretspec.templates."knot.env".path;
  settings = {
    server = {
      hostname = "knot.toyvo.dev";
      admins = [ "did:plc:fc23twplb6c5tpvq72eokesv" ];
      listen_addr = "0.0.0.0:5555"; # NOT the module's 127.0.0.1 default — Traefik dials nas:5555
    };
    atproto.plc_directory = "https://plc.directory";
    contact.email = "toyvo@toyvo.dev";
    git.object_format = "sha256";
    xrpc = {
      trusted_proxy_header = "x-forwarded-for";
      trusted_proxies = [ "10.1.0.1" ]; # router edge; only this proxy is trusted to set XFF
    };
  };
};
```

Notes: `lfs.store_path`, `repo.scan_path`, sealed-key and SSH host-key paths default under `stateDir` — leave them. `acl.admission` defaults `closed` — leave it. The module's `openFirewall` opens its non-loopback ports (5555 + SSH 2222).

```nix
services.tangled.spindle = {
  enable = true;
  server = {
    hostname = "spindle.toyvo.dev";
    owner = "did:plc:fc23twplb6c5tpvq72eokesv";
  };
  keyPath = config.services.secretspec.secrets.TANGLED_SPINDLE_KEY_PEM.path;
  contact.email = "toyvo@toyvo.dev";
  artifactStores.s3.bucket = ""; # local disk only; module default is Tangled's bucket
  pipelines.nixCache.readUrls = [
    "https://cache.nixos.org"
    "https://cache.toyvo.dev"
  ]; # read-only: no uploadUrl (see spec)
};
```

No `uploadUrl`, no attic. Admission defaults `closed`. Spindle state: try POOL via the module's `server.dbPath` / `server.repoDir` / disk-dir options pointing at `/mnt/POOL/tangled/spindle/…`; if any path fights the module's `StateDirectory = "spindle"` unit (it runs as root), fall back to module defaults and move on — don't fork the unit.

MicroVM image (upstream-documented pattern; module `imageDir` defaults to `/var/lib/spindle/images`, `defaultImage` is `nixos` — verify against the pinned module, adjust names if upstream renamed them):

```nix
systemd.tmpfiles.rules = [
  "L+ /var/lib/spindle/images/nixos - - - - ${inputs.tangled.packages.x86_64-linux.spindle-nixos-image}"
];
```

- [ ] **Step 3: Wire secretspec modes + the knot template**

In `services.secretspec.secrets`, add modes in the existing style (spindle unit runs as root; knot template owned by `knot`):

```nix
TANGLED_KNOT_MASTER_KEY.mode = "0444";
TANGLED_SPINDLE_KEY_PEM.mode = "0444";
```

In `services.secretspec.templates`, add:

```nix
"knot.env" = {
  owner = "knot";
  units = [ "knot-rs.service" ];
  content = ''
    KNOT_MASTER_KEY=${config.services.secretspec.secrets.TANGLED_KNOT_MASTER_KEY.placeholder}
  '';
};
```

And firewall: add `6555 # tangled spindle (spindle.toyvo.dev via Traefik)` to `networking.firewall.allowedTCPPorts` beside the Forgejo 3000 entry. (5555/2222 come from the knot module's `openFirewall`.)

- [ ] **Step 4: Build and verify the rendered config**

```bash
nix build .#nixosConfigurations.nas.config.system.build.toplevel
nix eval --json .#nixosConfigurations.nas.config.services.tangled.knot-rs.settings | head -c 600
```

Expected: toplevel builds (this also runs the knot module's build-time `knot-server validate` when the build platform can execute the binary, and realizes the spindle microVM image — slow the first time, that's fine). Rendered knot settings show `hostname = "knot.toyvo.dev"`, `git.object_format = "sha256"`, `listen_addr = "0.0.0.0:5555"`.

- [ ] **Step 5: Commit**

`nix fmt` first, then `jj describe -m "nas: tangled knot-rs + spindle services (POOL state, secretspec keys)"`.

---

### Task 4: homelab registry + router DNS/firewall/SSH relay

**Files:**

- Modify: `homelab.nix` (`nas.services`)
- Modify: `systems/router/configuration.nix`

**Interfaces:**

- Consumes: ports 5555/6555 + service names from Task 3; public domain `toyvo.dev`.

- Produces: Traefik routes `knot.toyvo.dev`/`spindle.toyvo.dev` (via `k3s-edge`), homepage entries, LAN + public DNS, `knot-ssh-relay` unit. Task 5 verifies the generated manifests.

- [ ] **Step 1: Register both services in `nas.services`** (beside `forgejo`)

```nix
knot = {
  port = 5555;
  subdomain = "knot";
  domain = "toyvo.dev";
  # git clients + ATProto relays need direct access; knot handles its own auth
  forwardAuthGate = false;
  displayName = "Tangled Knot";
  description = "Git Hosting (AT Protocol)";
  category = "Nas";
  icon = "si-atproto";
};
spindle = {
  port = 6555;
  subdomain = "spindle";
  domain = "toyvo.dev";
  forwardAuthGate = false;
  displayName = "Tangled Spindle";
  description = "CI for Tangled (AT Protocol)";
  category = "Nas";
  icon = "si-atproto";
};
```

(Builder: if `si-atproto` isn't in the homepage icon set, pick the closest existing glyph and note it — do not invent a new icon pipeline.)

- [ ] **Step 2: LAN DNS records** in `systems/router/configuration.nix` `zoneRecords`, mirroring `git`/`cache` exactly for `knot` and `spindle`: A → `10.1.0.1` (ttl 300, zone `toyvo.dev`), AAAA → `${ipv6NetworkPrefix}::1`, HTTPS with `svcPriority = "1"`, `svcTargetName = "."`, `svcParams = "alpn|h2"`. Keep the existing ECH comment applying to the new block (add the names to it or a "same for knot/spindle" note).

- [ ] **Step 3: Public DNS** — add `"knot.toyvo.dev"` and `"spindle.toyvo.dev"` to the `cloudflare-dyndns` domain list (beside `git.toyvo.dev`).

- [ ] **Step 4: SSH relay + firewall.** Clone `git-ssh-relay` (socat, TCP-LISTEN:22 on `${homelab.router.ip}` → `nas:22`) into `knot-ssh-relay`: listen **2223**, target `${homelab.nas.ip}:2222`, description updated, same hardening/user as the original (copy exactly, change only numbers/text). Add `2223` beside `22` in both router firewall port lists that carry 22 for git-over-SSH (WAN-facing and LAN lists around lines 242–255 — builder confirms both lists). Router sshd stays on 2222 — do not touch it.

- [ ] **Step 5: Build both toplevels**

```bash
nix fmt
nix build .#nixosConfigurations.nas.config.system.build.toplevel .#nixosConfigurations.router.config.system.build.toplevel
```

Expected: both build. Then confirm the edge manifests picked the new services up:

```bash
nix eval --json .#nixosConfigurations.nas.config.services.k3s-manifests 2>/dev/null | rg -o "knot.toyvo.dev|spindle.toyvo.dev" | sort -u
```

(Builder: if that attr path differs, find the k3s-edge output attr the same way `forgejo` appears in it — the check is "both hostnames present", not the exact path.)

- [ ] **Step 6: Commit**

`jj describe -m "homelab+router: knot/spindle edge routes, DNS, dyndns, ssh relay 2223"`.

---

### Task 5: Full-repo validation

**Files:**

- Modify: any file `nix fmt` reformats.

**Interfaces:**

- Consumes: Tasks 1–4.

- Produces: green light for Task 6's manual rollout (which must precede the first switch).

- [ ] **Step 1: Format and evaluate**

```bash
nix fmt
nix flake show >/dev/null && echo FLAKE_SHOW_OK
nix build .#nixosConfigurations.nas.config.system.build.toplevel .#nixosConfigurations.router.config.system.build.toplevel
```

Expected: all green. (Full `nix flake check` builds every package/check and is the CI monolith — run it only if cheap; the two toplevels + `flake show` are the gate for this change, per repo practice for host configs.)

- [ ] **Step 2: Sanity-check nothing else moved**

```bash
jj diff --stat   # or per-task diffs if already described
```

Expected: diff confined to `.tack/*`, `secretspec.toml`, `systems/nas/*`, `homelab.nix`, `systems/router/configuration.nix`, `docs/superpowers/*`, `todos.md` (Task 6). Forgejo blocks untouched — spot-check with `rg -n forgejo systems/nas/configuration.nix` that the forgejo/runner config is byte-identical to before. Rollback (per spec) is implicit: each task is its own jj commit, so reverting Tasks 3–4 + a switch restores the pre-Tangled state; POOL state is never deleted.

- [ ] **Step 3: Commit** any fmt fallout with the Task 4 commit or its own `jj describe -m "fmt: tangled nas changes"`.

---

### Task 6: Manual rollout — keys, vault, deploy, smoke tests (recorded in `todos.md`)

**Files:**

- Modify: `todos.md` (add the rollout checklist + follow-ups below; check items off as the user completes them)

**Interfaces:**

- Consumes: Tasks 1–5 merged; secretspec PAT login env on the nas (per `AGENTS.md`: root PAT at `/var/lib/secretspec/proton-pass-pat`, fs session env).

- Produces: live `knot.toyvo.dev` + `spindle.toyvo.dev`, verified end-to-end. **Ordering is a hard constraint: Steps 1–3 before any nas switch.**

- [ ] **Step 1: Record the rollout in `todos.md`**

New section `## Tangled knot/spindle on nas (2026-12-24)` with: the steps below as `- [ ]` items, plus follow-ups — knot SSH port-22 reshuffle when Tangled becomes primary; Forgejo/GitHub repo migration into SHA-256 knot repos; `.tangled` workflow ports; periodic backup of `/mnt/POOL/tangled` (same pending pattern as Forgejo dumps).

- [ ] **Step 2: Generate keys on the nas and back them up off-host**

```bash
openssl rand -base64 32                      # → knot master key (save to file, 0600)
openssl ecparam -name prime256v1 -genkey -noout -out spindle-key.pem   # spindle signing key
```

Copy both to an off-host location (Proton Pass itself counts, plus a second copy). Losing either is unrecoverable (Review Focus).

- [ ] **Step 3: Seed the vault programmatically**

With the nas's secretspec login env (`PROTON_PASS_KEY_PROVIDER=fs`, session dir + HOME under `/var/lib/secretspec/…`, per `systems/nas/secretspec-login.nix`):

```bash
secretspec set TANGLED_KNOT_MASTER_KEY -p protonpass --from-file knot-master-key.txt
secretspec set TANGLED_SPINDLE_KEY_PEM -p protonpass --from-file spindle-key.pem
```

(Builder/user: adjust exact CLI syntax to the pinned secretspec build — the invariant is `--from-file`, never paste.)

- [ ] **Step 4: Deploy**

```bash
deploy .#nas        # or nixos-rebuild switch --flake .#nas
deploy .#router     # DNS + dyndns + relay; can be first or second, independent
```

Expected: `knot-rs.service` and `spindle.service` active; `secretspec.service` clean (a failure here = Step 3 didn't land — stop and fix before anything else).

- [ ] **Step 5: Health + crawl checks**

```bash
curl -fsS https://knot.toyvo.dev/xrpc/_health
curl -fsS https://spindle.toyvo.dev/_health
knot-server --config /etc/knot/config.toml doctor   # on the nas; relays should show active
curl -X POST https://index.tangled.network/xrpc/com.atproto.sync.requestCrawl \
  -H 'Content-Type: application/json' -d '{"hostname":"knot.toyvo.dev"}'   # only if doctor shows no crawl
dig +short knot.toyvo.dev @1.1.1.1    # public record = WAN IP (dyndns landed)
```

- [ ] **Step 6: App-level smoke tests** (user, in browser/CLI)

1. tangled.org → Settings → Knots → add `knot.toyvo.dev`.
1. Create scratch repo; confirm SHA-256 (`git clone` then check object format / repo page).
1. Push over HTTPS and over `ssh://git@knot.toyvo.dev:2223/<did>/<repo>` (from LAN and, ideally, off-LAN).
1. Repo Settings → Pipelines → select `spindle.toyvo.dev`; push a trivial `.tangled/workflows/` workflow (e.g. `echo hello` in the `nixos` microVM image); confirm a green run.
1. Check homepage shows both entries; check `git.toyvo.dev` still answers (Forgejo untouched).

Expected: all green; check off the `todos.md` items as they pass, leaving only the follow-ups open.

- [ ] **Step 7: Commit** the `todos.md` updates (`jj describe -m "todos: tangled rollout steps + follow-ups"`). Do not push without user request.
