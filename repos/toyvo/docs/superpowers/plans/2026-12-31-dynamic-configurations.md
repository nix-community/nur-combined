# Dynamic System Registration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the hand-maintained registry in `configurations/default.nix` with filesystem scanning (`builtins.readDir`), renaming the 6 outputs whose names differ from their directories, and repairing the resulting `deploy.nodes` collisions/hostname changes in `flake.nix`.

**Architecture:** `configurations/default.nix` becomes a pure-builtin `scan` helper applied to `../systems` (entry `system.nix`), `./darwin` (entry `default.nix`), and `./home` (entry `default.nix`); directory name is the output name. `flake.nix` auto-generates deploy nodes from output names, so renamed hosts get override nodes pinning their previous hostnames (following the existing `pixel10a`/`pixel10a-nixos` precedent), and the two home overrides are repointed at the renamed home configs.

**Tech Stack:** Nix (builtins only in `configurations/default.nix` — it stays argument-less, imported as `import ./configurations` from `flake.nix`), deploy-rs node generation in `flake.nix`, jj for version control.

**Spec:** `docs/superpowers/specs/2026-12-31-dynamic-configurations-design.md`

## Global Constraints

- Directory name = output name, with no alias table (spec option 2, owner-approved).
- Renames are exactly these 6, nothing else added/dropped/renamed:
  `MacBook-Pro-NixOS`→`MacBook-Pro`, `MacMini-Intel-NixOS`→`MacMini-Intel`, `oracle-cloud-nixos`→`oracle-cloud`, `steamdeck-nixos`→`steamdeck` (nixosConfigurations); `deck@steamdeck`→`steamdeck`, `droid@debian`→`pixel10a` (homeConfigurations). Darwin outputs unchanged.
- `networking.hostName` values, `homelab.nix` keys, SSH aliases/DNS, and all directory locations (NixOS stays in `systems/`) are unchanged — host identities, not registration names.
- Directories without the entry file are skipped, not errors. Attrset values must stay lazy (a broken host fails only when its config is accessed).
- Historical mentions in `todos.md` are records, not instructions — leave them.
- Use `rg`/`fd`, not `grep`/`find` (project `AGENTS.md`). Version control is jj: do not push; leave commits/working copy for the owner's normal `jj bookmark set main -r @ && jj git push` flow.
- Run `nix fmt` before finishing (repo formatting requirement).

## Review Focus

- Same-name NixOS+Darwin output (`MacBook-Pro`): `autoNodes "nixos" // autoNodes "darwin"` silently shadows the NixOS deploy node — pinned by the deploy-node eval check in Task 1, Step 5.
- NixOS `steamdeck` output vs the pre-existing home-manager deploy override node named `steamdeck`: override would silently shadow the NixOS node — pinned by the same check.
- Hostname pinning mistakes: deploy-rs SSHes to `hostname`, so `oracle-cloud`, `MacMini-Intel`, `MacBook-Pro-NixOS`, `steamdeck-nixos` nodes must carry their old names as hostnames, not the directory names — pinned by hostname assertions in Task 1, Step 5.
- Eager evaluation: if `scan` forced imports of every host, one broken `system.nix` would break `nix flake show` for all hosts — pinned by checking `attrNames` evaluates quickly/cheaply in Task 1, Step 4 (names-only eval must not evaluate host configs).
- A missed consumer of an old name outside `flake.nix`: internal references were inventoried during brainstorming (only `flake.nix:122,138` plus `configurations/default.nix` itself); external scripts using `.#<old-name>` break knowingly per spec — pinned by the `rg` sweep in Task 2, Step 2.

---

### Task 1: Filesystem scan + deploy-node repair

**Files:**

- Modify: `configurations/default.nix` (complete rewrite, ~20 lines)
- Modify: `flake.nix:116-143` (`deployOverrides` attrset only)

**Interfaces:**

- Consumes: nothing. `configurations/default.nix` keeps its current interface: an argument-less attrset `{ nixosConfigurations; darwinConfigurations; homeConfigurations; }` (imported at `flake.nix:9`).
- Produces: renamed outputs per Global Constraints; `self.deploy.nodes` gains `MacBook-Pro-NixOS`, `steamdeck-nixos`, `oracle-cloud`, `MacMini-Intel` override nodes with pinned hostnames. Task 2 verifies these names/hostnames literally.

- [ ] **Step 1: Capture the baseline**

Run: `nix eval --json .#nixosConfigurations --apply builtins.attrNames` (repeat for `.#darwinConfigurations`, `.#homeConfigurations`, and `.#deploy.nodes`).
Expected: 19 nixos names (incl. the 4 old-style names), 2 darwin, 2 home (`deck@steamdeck`, `droid@debian`), deploy nodes incl. `MacBook-Pro`, `MacBook-Pro-NixOS`, `steamdeck`, `steamdeck-nixos`, `pixel10a`, `pixel10a-nixos`. Keep this output for the Step 4 diff.

- [ ] **Step 2: Rewrite `configurations/default.nix` as a scan**

Replace the entire file with:

```nix
let
  scan =
    dir: entryFile:
    builtins.listToAttrs (
      builtins.concatMap (
        name:
        if builtins.pathExists (dir + "/${name}/${entryFile}") then
          [
            (builtins.nameValuePair name (import (dir + "/${name}/${entryFile}")))
          ]
        else
          [ ]
      ) (builtins.attrNames (builtins.readDir dir))
    );
in
{
  nixosConfigurations = scan ../systems "system.nix";
  darwinConfigurations = scan ./darwin "default.nix";
  homeConfigurations = scan ./home "default.nix";
}
```

Note: the file intentionally takes no function arguments and uses only builtins (it is imported, not called with args, in `flake.nix`). If `dir + "/..."` path concatenation misbehaves for any of the three roots, fall back to interpolating each root explicitly per call site — do not introduce an argument-taking signature.

- [ ] **Step 3: Repair `deployOverrides` in `flake.nix`**

In the `deployOverrides` attrset (`flake.nix:116-143`):

1. `pixel10a` node: `config = "droid@debian"` → `config = "pixel10a"`.
2. `steamdeck` (home-manager) node: `config = "deck@steamdeck"` → `config = "steamdeck"`.
3. Add node `steamdeck-nixos` (mirrors the `pixel10a-nixos` pattern directly above it): `type = "nixos"`, `system = configurations.nixosConfigurations.steamdeck.pkgs.stdenv.hostPlatform.system`, `config = "steamdeck"`, `hostname = "steamdeck-nixos"`, `user = "toyvo"`. Exists because NixOS `steamdeck` would otherwise be shadowed by the home-manager node of the same name.
4. Add node `MacBook-Pro-NixOS`: same shape, `config = "MacBook-Pro"`, `hostname = "MacBook-Pro-NixOS"`, `system` from `configurations.nixosConfigurations.MacBook-Pro...`. Exists because NixOS `MacBook-Pro` would otherwise be shadowed by the Darwin node of the same name.
5. Add same-name override node `oracle-cloud`: `type = "nixos"`, `config = "oracle-cloud"`, `hostname = "oracle-cloud-nixos"`, `system` from `configurations.nixosConfigurations.oracle-cloud...`, `user = "toyvo"`. Same-name override replaces the auto-generated node; purpose is hostname pinning only.
6. Add same-name override node `MacMini-Intel`: same shape, `config = "MacMini-Intel"`, `hostname = "MacMini-Intel-NixOS"`, `system` from `configurations.nixosConfigurations.MacMini-Intel...`.

All six nodes use the existing `mkNode { type, system, config, hostname, user }` helper — no new helpers, no changes to `autoNodes`/`mkNode`.

- [ ] **Step 4: Verify output names — exactly the 6 renames, lazily**

Run: `nix fmt` (formats the new file; re-run name eval after), then the Step 1 eval commands for all three configuration sets.
Expected: nixos = baseline minus {`MacBook-Pro-NixOS`, `MacMini-Intel-NixOS`, `oracle-cloud-nixos`, `steamdeck-nixos`} plus {`MacBook-Pro`, `MacMini-Intel`, `oracle-cloud`, `steamdeck`}; home = {`steamdeck`, `pixel10a`}; darwin unchanged. This names-only eval completing without evaluating host configs also pins the laziness requirement (Review Focus #4).

- [ ] **Step 5: Verify deploy nodes and pinned hostnames**

Run: `nix eval --json .#deploy.nodes --apply builtins.attrNames`, then hostname spot-checks, e.g. `nix eval --raw .#deploy.nodes.MacBook-Pro-NixOS.hostname`, `.steamdeck-nixos.hostname`, `.oracle-cloud.hostname`, `.MacMini-Intel.hostname`, `.steamdeck.hostname`, `.pixel10a.hostname`.
Expected: node list contains `MacBook-Pro` (Darwin, auto), `MacBook-Pro-NixOS`, `steamdeck` (home-manager override), `steamdeck-nixos`, `oracle-cloud`, `MacMini-Intel`, `pixel10a`, `pixel10a-nixos`; hostnames are `MacBook-Pro-NixOS`, `steamdeck-nixos`, `oracle-cloud-nixos`, `MacMini-Intel-NixOS`, `steamdeck`, `debian` respectively. No node silently dropped (Review Focus #1–#3).

- [ ] **Step 6: Full evaluation check**

Run: `nix flake check --no-build`
Expected: passes (this evaluates all outputs incl. deploy checks wiring; slower than Step 4/5 but catches stale references).

### Task 2: Docs + final verification

**Files:**

- Modify: `AGENTS.md` (registration instructions only)
- Test: repo-wide `rg` sweep; `nix fmt`

**Interfaces:**

- Consumes: Task 1's final output names and deploy node names/hostnames (asserted literally below).
- Produces: docs matching the new convention; no code changes.

- [ ] **Step 1: Update `AGENTS.md` registration instructions**

Update the "Adding a New System" steps and the Architecture section so they no longer say to register machines in `configurations/default.nix`: creating `systems/<name>/system.nix` (NixOS), `configurations/darwin/<name>/default.nix`, or `configurations/home/<name>/default.nix` is sufficient, with the directory name becoming the flake output name. Note the caveat: a machine with both NixOS and Darwin configs under one directory name needs a workaround deploy node in `flake.nix` (see `MacBook-Pro-NixOS` there).

- [ ] **Step 2: Sweep for stale old-name references in Nix code**

Run: `rg -n 'MacBook-Pro-NixOS|MacMini-Intel-NixOS|oracle-cloud-nixos|steamdeck-nixos|deck@steamdeck|droid@debian' --glob '*.nix' .`
Expected remaining hits only where intentionally unchanged: `networking.hostName` lines in the four `systems/*/configuration.nix` files, `homelab.nix` keys, SSH alias/DNS strings in `modules/home/users/toyvo.nix`, and the new `flake.nix` override node names/hostnames from Task 1. Any other hit (e.g. another `.nix` file referencing `.#deck@steamdeck`) gets fixed or reported — do not silently leave it (Review Focus #5). `todos.md` hits are historical; leave them.

- [ ] **Step 3: Spot-check one renamed and one unchanged config evaluates to a toplevel**

Run: `nix eval .#nixosConfigurations.steamdeck.config.system.build.toplevel.drvPath` and `nix eval .#nixosConfigurations.nas.config.system.build.toplevel.drvPath`
Expected: both print a store drvPath. (Eval-only on purpose: building an x86_64-linux toplevel from a Darwin host is not a valid smoke test here.)

- [ ] **Step 4: Final format + evaluation**

Run: `nix fmt`, then confirm `nix fmt` made no further changes on a second run, and re-run `nix flake check --no-build`.
Expected: clean.

- [ ] **Step 5: Hand back**

Leave the change in the jj working copy described (e.g. `jj describe -m "feat(configurations): register systems dynamically from the filesystem"`). Do not push — the owner pushes via the repo's normal `jj bookmark set main -r @ && jj git push` flow.
