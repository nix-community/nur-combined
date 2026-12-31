# Dynamic system registration in `configurations/default.nix`

## Intent

Adding/removing a machine should not require editing a central registry.
`configurations/default.nix` derives `nixosConfigurations`,
`darwinConfigurations`, and `homeConfigurations` from the filesystem:
a directory under the relevant tree containing the conventional entry
file is a registered system, named after its directory.

## Current state

- NixOS (19): `systems/<dir>/system.nix`, hand-listed. 4 output names
  differ from their directory: `MacBook-Pro-NixOS` (`MacBook-Pro/`),
  `MacMini-Intel-NixOS` (`MacMini-Intel/`), `oracle-cloud-nixos`
  (`oracle-cloud/`), `steamdeck-nixos` (`steamdeck/`).
- Darwin (2): `configurations/darwin/<name>/default.nix`; names already
  match directories.
- Home (2): `configurations/home/{steamdeck,pixel10a}/default.nix`, but
  output names are `deck@steamdeck` / `droid@debian`.

## Chosen approach (option 2: pure convention, rename outputs)

`configurations/default.nix` becomes a `readDir` scan. No alias table,
no per-host registration step. Consequences accepted:

Renamed flake outputs (directory name wins):

| Old                                       | New             |
| ----------------------------------------- | --------------- |
| `nixosConfigurations.MacBook-Pro-NixOS`   | `MacBook-Pro`   |
| `nixosConfigurations.MacMini-Intel-NixOS` | `MacMini-Intel` |
| `nixosConfigurations.oracle-cloud-nixos`  | `oracle-cloud`  |
| `nixosConfigurations.steamdeck-nixos`     | `steamdeck`     |
| `homeConfigurations."deck@steamdeck"`     | `steamdeck`     |
| `homeConfigurations."droid@debian"`       | `pixel10a`      |

Unchanged: `networking.hostName` values, `homelab.nix` keys, SSH
aliases/DNS (`steamdeck-nixos.internal`, etc.), all directory locations
(NixOS stays in `systems/`, no moves), Darwin outputs.

Alternatives considered: (1) scan + small alias table preserving old
names — rejected by owner in favour of pure convention; (3) per-directory
declared names — rejected as over-engineering for 6 mismatches.

## Scanning semantics

- `nixosConfigurations`: directories in `../systems` containing `system.nix`.
- `darwinConfigurations`: directories in `./darwin` containing `default.nix`.
- `homeConfigurations`: directories in `./home` containing `default.nix`.
- Name = directory name; value = `import` of the entry file. Directories
  without the entry file (future shared/asset dirs) are skipped, not errors.
- Attrset values stay lazy: scanning evaluates names/paths only; a broken
  host's `system.nix` fails only when that configuration is accessed.
- As with any flake input, scanning sees the tracked tree (a brand-new,
  untracked host directory appears after it is added to version control).

## Required `flake.nix` adjustments

`deploy.nodes` auto-generation uses the output name as node name and
hostname (`autoNodes nixos // autoNodes darwin // deployOverrides`).
Renames create two collisions that do not exist today:

- NixOS `MacBook-Pro` vs Darwin `MacBook-Pro` — Darwin would silently
  shadow the NixOS node.
- NixOS `steamdeck` vs the home-manager override node `steamdeck` —
  the override would silently shadow the NixOS node.

Fix, following the existing `pixel10a` / `pixel10a-nixos` precedent:

- Add `MacBook-Pro-NixOS` and `steamdeck-nixos` deploy-override nodes
  pointing at the renamed NixOS configs, with `hostname` pinned to the
  previous names (`MacBook-Pro-NixOS`, `steamdeck-nixos`) so deploy-rs
  SSH targeting via existing aliases/DNS is unchanged.
- Pin `hostname` via same-name overrides for `oracle-cloud`
  (`oracle-cloud-nixos`) and `MacMini-Intel` (`MacMini-Intel-NixOS`) —
  their SSH/DNS names follow the old names; no node-name collision.
- Update home deploy overrides: `config = "droid@debian"` → `"pixel10a"`,
  `config = "deck@steamdeck"` → `"steamdeck"`. Node names and hostnames
  (`debian`, `steamdeck`) unchanged.

Known inherent limitation: a future machine existing as both NixOS and
Darwin under one directory name (the `MacBook-Pro` case) needs a
workaround deploy node like the above. Acceptable; the alternative
(unique-name enforcement) is complexity for a rare case.

## Docs

- `AGENTS.md`: replace "register it in `configurations/default.nix`"
  steps (Adding a New System) with "create the directory with its entry
  file"; note the deploy-collision caveat.
- Historical mentions in `todos.md` (past-tense deploy logs, e.g.
  `.#MacMini-Intel-NixOS`) are records, not instructions — leave them.

## Verification

- Before/after `nix flake show` (or `builtins.attrNames` eval) diff:
  exactly the 6 renames above, nothing added/dropped.
- `nix flake check --no-build` green (catches renamed-output references
  in `flake.nix` deploy generation).
- Spot-build one renamed config's toplevel drv path (e.g. `wsl` or
  `nas` unchanged, plus `steamdeck` renamed) to confirm imports resolve.
- `nix fmt` clean.
