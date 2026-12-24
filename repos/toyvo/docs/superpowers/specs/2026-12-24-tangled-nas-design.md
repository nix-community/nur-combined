# Tangled (knot + spindle) on the nas — design

Date: 2026-12-24. Status: approved (approach A and this doc, 2026-12-24).

## Intent and why

The user is migrating from Forgejo (`git.toyvo.dev`, native on the nas) to
[Tangled](https://tangled.org), the AT Protocol-based git collaboration
platform. This change makes both available at once: a self-hosted Tangled
**knot** (git storage, Rust `knot-server`) and **spindle** (CI runner) on the
nas, alongside the untouched Forgejo. Repo migration to Tangled is a later
project ("Tangled primary later"); this change only stands the services up.

## Goals

- `knot.toyvo.dev` and `spindle.toyvo.dev` live on the nas, publicly reachable
  via the existing Traefik edge (wildcard `*.toyvo.dev` TLS already covers them).
- Knot repositories created in **SHA-256** object format (user's decision:
  existing repos are SHA-1, GitHub now supports SHA-256 mirroring, so cut over
  cleanly rather than pin the knot to SHA-1).
- Knot SSH on the module's non-default port **2222** for now (nas sshd owns 22;
  the router's 22→nas relay serves Forgejo). Revisit when Tangled is primary.
- Both services survive reboot, are in the homelab registry (homepage entries,
  edge routes), and their irreplaceable keys are vaulted in secretspec.

## Non-goals

- No repo migration from Forgejo/GitHub, no `.forgejo/workflows` → `.tangled`
  workflow porting. Forgejo and its runner stay exactly as-is.
- No self-hosted Tangled frontend or index (upstream: frontend self-hosting is
  "coming soon"). The web UI is tangled.org's appview talking to our knot/spindle.
- No authentik forward-auth gate on either host (ATProto auth is the gate, same
  rationale as Forgejo's `forwardAuthGate = false`).
- Spindle admission stays closed (owner + allowlist only).

## Constraints

- The knot's hostname _is_ its identity (`did:web:<hostname>`) and the spindle's
  likewise — names must be permanent public `toyvo.dev` subdomains, not
  `diekvoss.net` (LAN-only; tangled.org/relays must crawl them).
- `AGENTS.md` public-exposure rules apply: `toyvo.dev` is internet-facing, so
  no default/weak credentials, no unauthenticated write access. Both services
  authenticate via ATProto; knot `acl.admission = "closed"` (members only —
  the user is first member/admin), spindle `admission = "closed"`.
- Secrets never enter git or the Nix store: knot master key and spindle signing
  key live in the Proton Pass vault via secretspec (nas manifest), following the
  existing `FORGEJO_RUNNER_TOKEN_NAS` / template patterns. Both keys are
  lose-it-and-it's-gone (knot master key unseals all repo signing keys; spindle
  key is its published DID document key) — manual off-host backup is a rollout
  step, noted in `todos.md`.
- Repo convention: flake inputs are pinned in `.tack/pins.toml` (lock:
  `.tack/pins.lock.json`), host wiring is in `systems/nas/configuration.nix`
  (inputs reach it via `specialArgs` from `systems/nas/system.nix`), public
  services are registered in `homelab.nix`, DNS in
  `systems/router/configuration.nix`.

## Approaches considered

**A. Native NixOS modules from the Tangled flake (chosen).** Add
`tangled = { url = "git+https://tangled.org/did:plc:j5hmlfdrwkvtxm7cjmu7j2is" }`
to `.tack/pins.toml` (its own `nixpkgs` follows `nixos-unstable` via
`all_follow`), import `inputs.tangled.nixosModules.knot-rs` and
`...spindle` in the nas config next to Forgejo, register both in `homelab.nix`.
Canonical upstream path; upgrades = `tack update tangled` (or lock regen);
spindle gets real KVM for its microVM engine. Cost: one more flake input, and
the spindle microVM image is a large store path.

**B. k3s manifests.** Knot has an OCI image (`atcr.io/tangled.org/knot`), but
the spindle has _no_ container image (upstream: build with Nix) and wants KVM
for microVMs — miserable in a pod. Splits the pair across mechanisms, against
the Forgejo-is-native-on-POOL precedent. Rejected.

**C. Hand-rolled podman/docker compose.** Same spindle-image problem as B,
plus self-maintained compose outside the flake. Rejected.

## The design (approach A)

### Flake input

- `.tack/pins.toml`: add `tangled` pin as above; regenerate
  `.tack/pins.lock.json` with the repo's tack tooling and confirm
  `nix flake show` still evaluates.

### Knot (`services.tangled.knot-rs` in `systems/nas/configuration.nix`)

- `stateDir = "/mnt/POOL/tangled/knot"` (beside Forgejo's `/mnt/POOL/forgejo`);
  the module tmpfiles-creates `repos/`, `lfs/`, sealed-key and SSH host key dirs
  under it and renders `/etc/knot/config.toml` (`sshd` key generated on first start).
- `settings.server.hostname = "knot.toyvo.dev"`,
  `admins = [ "did:plc:fc23twplb6c5tpvq72eokesv" ]` (toyvo.dev, verified
  against plc.directory).
- `settings.git.object_format = "sha256"` — explicit, though it's the module
  default, because it's a one-way door for new repos.
- `settings.atproto.plc_directory = "https://plc.directory"` (required, no default).
- `settings.contact.email` — builder's call; suggest `toyvo@toyvo.dev`.
- `settings.server.listen_addr = "0.0.0.0:5555"` (builder: confirm module
  default `127.0.0.1:5555` is overridden — the Traefik edge on the router dials
  `nas:5555`, loopback won't do). `openFirewall` (module default) opens 5555/2222.
- `settings.xrpc.trusted_proxy_header = "x-forwarded-for"` with
  `trusted_proxies = [ "10.1.0.1" ]` (the router edge), so per-client rate
  limiting keys on real clients (upstream recommendation; freeform settings pass through).
- SSH stays `[::]:2222` (module default, no `ssh_listen_addr` override).
- `environmentFile` = a new secretspec template `knot.env` (owner `knot`,
  units `[ "knot-rs.service" ]`) rendering `KNOT_MASTER_KEY=${…placeholder}` from
  vault item `TANGLED_KNOT_MASTER_KEY` (bare base64 value; the template adds the name).

### Spindle (`services.tangled.spindle`)

- Standalone role (module default): `server.hostname = "spindle.toyvo.dev"`,
  `server.owner = "did:plc:fc23twplb6c5tpvq72eokesv"`, `contact.email` as above,
  `artifactStores.s3.bucket = ""` (logs/artifacts on local disk — the module
  default points at Tangled's own `tangled-logs` bucket; we keep ours home).
- `keyPath` = secretspec secret `TANGLED_SPINDLE_KEY_PEM` path (the EC P-256 PEM
  itself is the vault value; generated once with
  `openssl ecparam -name prime256v1 -genkey -noout`).
- MicroVM engine: `systemd.tmpfiles` symlink
  `/var/lib/spindle/images/nixos` → `inputs.tangled.packages.x86_64-linux.spindle-nixos-image`
  exactly as upstream documents; `pipelines.microvm.imageDir` set accordingly if
  the module defaults don't already land there (builder verifies against the module).
- State under `/mnt/POOL/tangled/spindle` if the module's `dbPath`/`repoDir`/
  disk-dir options allow it cleanly (builder's call; module defaults in
  `/var/lib/spindle` are acceptable — note the nas root is not the POOL, so POOL
  is preferred for backup parity with Forgejo).
- Nix cache: read-only, `pipelines.nixCache.readUrls = [ "https://cache.nixos.org" "https://cache.toyvo.dev" ]`, **no upload URL**
  (upstream: an upload URL is trusted by every later workflow; admission is
  closed today, but don't wire the footgun in).
- Admission closed (default): only toyvo's repos run until
  `spindle allowlist add <handle>` is run by hand.

### Edge, DNS, firewall (the boring, load-bearing parts)

- `homelab.nix`, `nas.services`: add `knot` (port 5555) and `spindle`
  (port 6555), `domain = "toyvo.dev"`, `forwardAuthGate = false`, category
  `Nas`, displayName/description, an icon in the existing `sh-`/`si-` style
  (builder picks; e.g. `si-atproto` if it exists in the icon set, else a tangled/generic glyph).
  This generates the Traefik IngressRoutes (public entrypoint, wildcard TLS)
  and homepage entries automatically. Traefik passes websocket upgrades, which
  both services need.
- `systems/router/configuration.nix`:
  - LAN DNS: add `knot`/`spindle` zone records mirroring `git`/`cache`
    exactly — A → `10.1.0.1`, AAAA → router ULA, HTTPS svcParams `alpn|h2`
    (same ECH rationale as the existing comment).
  - Public DNS: add `knot.toyvo.dev` and `spindle.toyvo.dev` to the
    `cloudflare-dyndns` domain list so Cloudflare gets A records at the WAN IP.
  - SSH reachability: public/LAN clone URLs use explicit ports anyway because
    the Tangled client's port-22 assumption isn't met. Add a `knot-ssh-relay`
    socat unit mirroring `git-ssh-relay` (TCP-LISTEN **2223** on the router IP
    → `nas:2222`), open 2223 in the router's WAN/LAN firewall lists alongside 22,
    record the clone form `ssh://git@knot.toyvo.dev:2223/<did>/<repo>` in
    `todos.md`. (Builder: if socat-relay parity proves awkward, LAN-only SSH
    direct to `nas:2222` is the acceptable fallback — but the relay is the design.)
- nas firewall: the knot module's `openFirewall` opens 2222/5555; add 6555
  (spindle) to `networking.firewall.allowedTCPPorts` beside 3000 (Forgejo).
  These ports are reachable on the LAN and via the router edge; the router does
  not NAT 5555/6555 from the WAN (only 2223 for SSH, and 443 via Traefik).

### Secrets registration

- Root `secretspec.toml`: `TANGLED_KNOT_MASTER_KEY`, `TANGLED_SPINDLE_KEY_PEM`
  with descriptions (canonical registry).
- `systems/nas/secretspec.toml`: same keys, `providers = ["protonpass"]`.
- `systems/nas/configuration.nix`: secret modes (`0444` like peers, owner as
  needed — knot template owned by `knot`; spindle key readable by the spindle
  service user, builder confirms the module's user) and the `knot.env` template.

### Manual rollout steps (after the switch; tracked in `todos.md`)

1. Generate both keys on the nas; back copies up off-host (password manager /
   second machine) _before_ seeding — the knot master key especially.
1. Seed vault items programmatically: `secretspec set TANGLED_KNOT_MASTER_KEY -p protonpass --from-file …` (and likewise the spindle PEM), per host
   login-hook env. Never paste PEM/base64 through chat/clipboard (whitespace
   mangling rule in `AGENTS.md`).
1. `deploy .#nas` (or rebuild switch), then router switch for DNS/dyndns/relay.
1. Verify: `curl https://knot.toyvo.dev/xrpc/_health`,
   `curl https://spindle.toyvo.dev/_health`,
   `knot-server doctor` (relay crawl), requestCrawl if a relay lags.
1. In tangled.org: Settings → Knots → add `knot.toyvo.dev`; create a scratch
   repo, confirm SHA-256, push over SSH `:2223` and HTTPS; repo Settings →
   Pipelines → select `spindle.toyvo.dev`, push a trivial `.tangled/workflows/`
   workflow and watch it run in a microVM.

### Rollback

Disable both module `enable`s (or revert the commit), switch nas; router
DNS/dyndns/relay entries can stay harmlessly or be reverted. State on the POOL
is retained untouched. Forgejo is never modified by any of this.

## Builder's calls (not user decisions)

- Contact email addresses; homepage icons; spindle state under POOL vs defaults.
- Whether `spindle-nixos-image` symlink target needs `imageDir` explicitly set.
- Exact secret file modes/owners for the knot template and spindle key.
- Relay port if 2223 collides with anything found at build time.

## Follow-ups to record in `todos.md` at implementation

- Knot SSH on port 22 reshuffle (move nas sshd / router relay) when Tangled
  becomes primary.
- Forgejo/GitHub repo migration into SHA-256 knot repos; `.tangled` workflow
  ports for CI (this repo's `.forgejo/workflows` included).
- periodic knot/spindle state backup (POOL snapshot policy, like Forgejo's
  pending `services.forgejo.dump` item).
