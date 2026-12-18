# Upstream

- Source: https://github.com/thedivergentai/GD-Agentic-Skills
- Commit: db004d74c40686ca2f7a35fe067b119a9cda593e (2026-10-16)
- Imported: 2026-12-18, `skills/godot-*` (100 skills, 3,660 files), byte-identical to the commit
- License: LGPL-3.0, see [LICENSE](LICENSE)
- Target engine: Godot 4.7

## Local changes

Every local change to the upstream files is a separate commit after the import, so a resync can replay it:

1. Re-import `skills/godot-*` at the new commit, byte-identical, and update this file.
2. Replay the local-change commits and fix any conflicts.
3. Run `bun scripts/lint-skills.js profiles/godot` from the catalog root.

## Scripts

`godot-builder`, `godot-agent-vision`, `godot-monte-carlo-balancer` and `godot-rea` ship Python, PowerShell, shell and Rust tooling that an agent may run in a game project. The scripts write only inside the project (for example `addons/` and `.gdskills/`) and make no network calls. `godot-agent-vision` needs Pillow; `godot-monte-carlo-balancer` needs a Rust toolchain.
