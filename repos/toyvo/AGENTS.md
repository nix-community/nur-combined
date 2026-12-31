# AGENTS.md

Guidance for AI coding agents working in this Nix/NixOS configuration repository.

## Repository Overview

Dual-purpose Nix flake: a **NUR (Nix User Repository)** publishing custom packages, and a **shared system configuration** for 20 machines across NixOS, nix-darwin, and Home Manager.

- GitHub: `ToyVo/nixcfg`
- Primary branch: `main`
- Uses `nixos-unstable` as base nixpkgs

## Build, Lint, and Test Commands

### Formatting (Required Before Commit)

```bash
nix fmt                          # Format all files (nixfmt, prettier, yamlfmt, mdformat)
```

### Evaluation and Building

```bash
nix flake show                   # Show all flake outputs (evaluation check)
nix flake check                  # Run all flake checks

# Build specific system configurations
nix build .#darwinConfigurations.MacBook-Pro.config.system.build.toplevel
nix build .#nixosConfigurations.nas.config.system.build.toplevel

# Build specific packages
nix build .#packages.x86_64-linux.fabricServers.fabric-1-21-4

# Build and run
```

### Development Environment

```bash
nix develop                      # Enter dev shell with tools and git hooks
```

### Deployment (System Updates)

```bash
# NixOS
nixos-rebuild switch --flake .#<hostname>

# nix-darwin (macOS)
darwin-rebuild switch --flake .#<hostname>

# Home Manager
home-manager switch --flake .#<hostname>

# deploy-rs (remote nodes defined in flake.nix, e.g. nas)
deploy .#<hostname>
```

**No Traditional Tests**: This repo has no unit tests. Validation is via `nix flake show` (evaluation check) and building outputs. CI builds the aggregate `checks.<system>.all` derivation with a single `nix build` (cachix `watch-store` pushes results).

## Code Style Guidelines

### Nix Language Style

- Use `nixfmt` for formatting (enforced by `nix fmt`)
- Prefer `lib.mkEnableOption` and `lib.mkOption` for module options
- Use `lib.mkIf` for conditional config, `lib.mkDefault` for defaults
- Functions: `camelCase` for parameters, lowercase for local vars
- Modules: `cfg = config.path.to.option` pattern for accessing config
- Use `with lib;` sparingly; prefer explicit `lib.` prefix for clarity

### Module Structure

```nix
{ config, lib, pkgs, ... }:
let
  cfg = config.myModule.option;
in
{
  options.myModule.option = {
    enable = lib.mkEnableOption "description";
    setting = lib.mkOption {
      type = lib.types.str;
      default = "value";
      description = "Description here";
    };
  };

  config = lib.mkIf cfg.enable {
    # Configuration here
  };
}
```

### Package Structure

Entry point is always `default.nix` (package directories have no
`package.nix`). Two shapes, chosen by whether the package needs
version pinning:

- **Simple** — `default.nix` is the whole derivation inline.
- **Version-tracked** — `derivation.nix` holds the derivation,
  `versions.json` pins the upstream source (kept in sync with
  `flake.lock`/`.tack` by the update tooling), and `default.nix` is
  the `callPackage` shim wiring them together. Use this shape when
  an update script or tack pin needs a machine-readable version;
  don't add `versions.json` to packages nothing updates automatically.

Inline `default.nix` example:

```nix
{ lib
, stdenv
, fetchurl
, # ... other deps
}:

stdenv.mkDerivation rec {
  pname = "package-name";
  version = "1.0.0";

  src = fetchurl {
    url = "...";
    hash = lib.fakeHash; # Replace after first build attempt
  };

  meta = {
    description = "Brief description";
    homepage = "https://example.com";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ toyvo ];
    mainProgram = "program-name";
  };
}
```

### Imports and Dependencies

- Use `callPackage` pattern for package dependencies
- Prefer `pkgs.callPackage` over direct imports
- For flakes: explicit inputs in `flake.nix`, use `inputs.nixpkgs.follows` to reduce duplication
- Access custom lib functions via `self.lib`

### Naming Conventions

- **Files/Directories**: `kebab-case` (e.g., `fabric-servers`, `k3s-edge`)
- **Nix Attributes**: `camelCase` (e.g., `nixosConfigurations`, `darwinConfigurations`)
- **Module Options**: `camelCase` (e.g., `containerPresets`, `programs.bat`)
- **Packages**: match upstream naming where possible

### Error Handling

- Use `lib.mkOption` with appropriate `type` for validation
- Fail fast with `throw` or `assert` for impossible states
- Use `lib.optional` and `lib.optionals` for conditional lists
- For package hashes: start with `lib.fakeHash`, run build, copy actual hash

### Secrets Management

- Uses SecretSpec (cachix/secretspec PR #569 Nix integration) with Proton Pass as the value store; sops-nix was fully removed 2026-12-23
- Per-host value-free manifests (`systems/<host>/secretspec.toml` for system; the shared `modules/home/toyvo-secretspec.toml` for HM, wired up by `modules/home/secretspec.nix`) via `pkgs.writeText`; root `secretspec.toml` is the canonical key registry
- Each machine has an imperative PAT file (root `/var/lib/secretspec/proton-pass-pat`, toyvo `~/.local/state/protonpass/proton-pass-pat`, both 0600) — never in git/Nix store; PAT sessions expire after 2h and are lazily renewed by login hooks
- **Never commit unencrypted secrets**; seed vault items programmatically (`secretspec set --from-file`), never by paste (PEM whitespace mangling)
- nas additionally syncs vault → k8s Secrets hourly (`secretspec-k8s-sync` unit)

## Architecture

### Module Tree (`modules/`)

Each tree has a `default.nix` that is a pure name→path **registry** (no auto-discovery,
no aggregator imports). Each module declares its own dependent-module `imports`, and
system/home configurations import only the modules they use:

| Directory         | Scope        | Description                                       |
| ----------------- | ------------ | ------------------------------------------------- |
| `modules/os/`     | Shared       | OS-agnostic config for NixOS and Darwin           |
| `modules/nixos/`  | NixOS        | Linux-specific: services, containers, filesystems |
| `modules/darwin/` | Darwin       | macOS-specific: ollama, podman                    |
| `modules/home/`   | Home Manager | User-level programs, user profiles                |
| `modules/flake/`  | flake-parts  | Flake-level modules                               |

Exposed as flake outputs `nixosModules` / `darwinModules` / `homeModules` / `osModules` /
`flakeModules` (plus `modules.<tree>` aliases). Machine configs consume them individually via
`inputs.nixcfg.modules.<tree>.<name>` (e.g. `inputs.nixcfg.modules.nixos.boot`).
User-profile home modules (`modules.home.{toyvo,chloe,root,agent,...}`) pull in the program
and `nixcfg` modules they need, so a `home.nix` typically imports only its profile(s).

### System Configurations (`configurations/`)

Darwin and Home Manager machines live in `configurations/<class>/<hostname>/`;
NixOS machines live in `systems/<hostname>/`. Each machine directory contains:

- `default.nix`: Function of flake inputs returning the built configuration
  (`nixosSystem` / `darwinSystem` / `homeConfiguration`); wires up `specialArgs`
  (`homelab`, `stablePkgs`, `unstablePkgs`, ...)
- `configuration.nix`: System configuration (NixOS/Darwin)
- `home.nix`: Shared Home Manager config, where applicable

Registration is filesystem-derived: `configurations/default.nix` scans `systems/`
(NixOS, entry `system.nix`), `configurations/darwin/` and `configurations/home/`
(entry `default.nix`), and each directory's name becomes the flake output name
(e.g., `nixosConfigurations.nas` from `systems/nas/`). There is no registry to
edit — adding the directory (with its entry file) is enough.

The same hostname appearing in both trees is intentional, not duplication:
`MacBook-Pro` has a NixOS config (`systems/`, dual-boot) and a nix-darwin
config (`configurations/darwin/`); `steamdeck` and `pixel10a` pair a NixOS
config in `systems/` with a standalone `homeConfiguration` in
`configurations/home/`. Work Macs live in `configurations/darwin/` named by
hardware serial (`FQ-M-<serial>/`) since they have no stable hostname in
this repo.

### Homelab Service Registry (`homelab.nix`)

`homelab.nix` is the single source of truth for homelab hosts and the services
running on them: IP/MAC addresses plus a `services` attrset per host with fields
like `port`, `subdomain`, `domain` (default `diekvoss.net`), `forwardAuthGate`
(default `true`; gates the vhost behind authentik), `selfSigned`, and homepage
metadata (`displayName`, `description`, `category`, `icon`, `widget`).

Consumers:

- `modules/nixos/k3s/edge.nix` (manifests deployed from the nas) — generates an IngressRoute `<subdomain>.<domain>` → `http://<host ip>:<port>` for every service on a
  `10.1.0.0/16` or `10.200.0.0/16` host, served by the single Traefik DaemonSet pinned to the router. TLS uses the `*.diekvoss.net` /
  `*.toyvo.dev` wildcard ACME certs (Cloudflare DNS challenge, synced into the cluster). See
  "Domains and Public Exposure" below for how route visibility is chosen.
- `configurations/nixos/nas/homepage.nix` — generates homepage-dashboard
  entries grouped by `category`.

To expose a new service: add its entry to `homelab.nix`, run it on its host, and
open the host firewall port. DNS records for the public domains are managed in
Cloudflare (manually, except `toyvo.dev`, which uses dyndns).

Note on SSH: the router's admin sshd listens on port **2222** (client config in
`modules/home/programs/ssh.nix`). TCP/22 on the router is relayed to the nas
(`knot-ssh-relay` service) so Tangled knot git-over-SSH works on the standard
port (the knot owns port 22 on the nas; nas sshd moved to **2222**, client
config in `modules/home/users/toyvo.nix`). Forgejo was dropped 2026-12-24
(state retained at `/mnt/POOL/forgejo`).

### Domains and Public Exposure

- `diekvoss.net` — **internal-only**: only resolvable within the home network.
  As defense in depth, its Traefik routes carry an IP allow-list for LAN/private ranges only,
  and services are gated behind authentik forward-auth by default
  (`forwardAuthGate = true`). Exposure risk is low, but don't treat it as
  nonexistent — the network has guest/IoT VLANs.
- `toyvo.dev` and `diekvoss.com` — **public internet-facing**: anything exposed
  on these domains is reachable by the entire world, so keep security top of
  mind. Their Traefik routes are served on the public entrypoint. Requirements for anything
  public: strong authentication (prefer authentik forward-auth or OIDC), no
  default/weak credentials, no unauthenticated write access, no sensitive data
  on unauthenticated endpoints, and the minimal set of open ports. Think twice
  before setting `domain = "toyvo.dev"` or `public = true` on a service.

### Packages (`pkgs/`)

NUR-style: each package lives in `pkgs/<name>/` (entry point `package.nix` or
`default.nix`) and is registered **explicitly** in the repository root
`default.nix` via `callPackage`. `flake.nix` exposes the result as
`legacyPackages`, filters derivations into `packages.<system>`, and publishes
them via `overlays/`. Common pattern: `package.nix` calls `derivation.nix` with
versions from `versions.json`.

### Custom Library (`lib/`)

Exposed as `self.lib`. Key utilities:

- `flattenPkgs` / `outputsOf` — Flatten package sets into derivations for checks
- `isBuildable` / `isCacheable` / `isReserved` / `forSystem` — Filter which derivations CI builds
- `platformsOf` — Platform lists for packages
- `mkWrappedProgram` — Wrapper helper for programs with extra args/env
- `maintainers.toyvo` — Maintainer entry, merged into nixpkgs `lib` for packages

## Common Patterns

### Adding a New System

1. Create the machine directory: `systems/<hostname>/` (NixOS),
   `configurations/darwin/<hostname>/`, or `configurations/home/<hostname>/`
1. Add the entry file (`system.nix` for NixOS, `default.nix` otherwise;
   function of flake inputs returning the `*System` call) and
   `configuration.nix` (NixOS/Darwin) or `home.nix` (Home Manager).
   The directory name becomes the flake output name — no registration step.
1. Optionally add a `deploy.nodes.<hostname>` entry in `flake.nix` for deploy-rs.
   Standard nodes are auto-generated from the configurations; a machine with
   both NixOS and Darwin configs under one directory name (or a NixOS config
   sharing a name with a home deploy node) needs a workaround node there
   (see `MacBook-Pro-NixOS` / `steamdeck-nixos` in `flake.nix`)

### Adding a New Package

1. Create `pkgs/<name>/`
1. Add `package.nix` (function accepting deps)
1. Register it in the repository root `default.nix` via `callPackage`

### Adding a New Module

1. Place the `.nix` file under the appropriate `modules/<tree>/`
1. Register it as `name = ./file.nix;` in that tree's `default.nix` registry
1. Declare its dependencies via its own `imports = [ ... ];` (same-ecosystem modules only;
   cross-ecosystem option writes like NixOS→Home Manager are satisfied by the host
   importing both sides, and NixOS-only namespaces like `config.ids` must not be
   imported from shared `modules/os/` code — NixOS hosts co-import `modules.nixos.ids`)
1. Import it explicitly in the host `configuration.nix`/`home.nix` files that need it via
   `inputs.nixcfg.modules.<tree>.<name>` (or `self.modules.<tree>.<name>`) — never re-add
   an aggregator that imports everything

## Binary Caches

Configured substituters:

- `https://cache.nixos.org`
- `https://nix-community.cachix.org`
- `https://cache.toyvo.dev` — served by Harmonia on the nas out of its local
  store. Automatically excluded from substituters on the machine serving it
  (`nixcfg.nix.excludeOwnCache`, defaults to `services.harmonia.cache.enable`), and
  the nas resolves the domain to the router's LAN IP so trusted-user/CI builds
  that pick it up from the flake's `nixConfig` don't hairpin the WAN.

## Git Hooks

Dev shell includes pre-commit and pre-push hooks (auto-enabled):

- Pre-commit: formatting checks
- Pre-push: validation checks

Hooks configured in `flake.nix` via `devshell` module.

## Version Control (jj)

This repo uses **jj** (Jujutsu) for version control, not git. When pushing changes:

```bash
# Move main bookmark to current commit and push
jj bookmark set main -r @ && jj git push
```

**Never use `jj git push --all` or create new bookmarks without explicit user request.**

The standard workflow is:

1. Make changes
1. `jj describe -m "commit message"`
1. `jj bookmark set main -r @ && jj git push`

## Downstream Usage

Work machine config imports this flake and uses `nixcfg.lib.darwinSystem` to inherit shared modules/overlays.

## Todo Tracking

Outstanding follow-up work lives in [`todos.md`](todos.md).

**Standing instruction for agents: keep `todos.md` up to date automatically.**

- When you complete work that has an entry in `todos.md`, check it off (or
  remove it) in the same change.
- When you defer work, leave a manual step for the user, or notice a worthwhile
  improvement you don't implement, add it to `todos.md` before finishing.
- Check `todos.md` when starting related work and pick up open items when asked.

Likewise, keep this `AGENTS.md` current: when you change the repository
structure, registration patterns, or workflows, update the relevant sections in
the same change.
