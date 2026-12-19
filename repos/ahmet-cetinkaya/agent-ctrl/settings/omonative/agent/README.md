# OMO agent settings (reference copy)

`settings/omonative/agent/settings.json` records the stable Pi-family preferences that the live `~/.omo/agent/settings.json` should keep: `theme` and the `packages` list. Nothing applies this directory.

`agent-ctrl apply omonative` writes only `AGENTS.md`, `prompts/`, `skills/`, `agents/` and `mcp.json` under `~/.omo/agent`, never `settings.json`. `~/.omo/agent/skills` and `prompts` are real directories owned by that apply, not symlinks into `~/.pi/agent`, so it does not touch the Pi tree managed by `apply pi`.

The live file also holds session-local state: `lastChangelogVersion`, `changelogSeen`, `tipsHistory`, `tuiMode`, `defaultProvider`, `defaultModel`, `favoriteModels`, `modelThinkingLevels`, and `modelLastOnThinkingLevels`. Never copy the reference over it. To reconcile the two, compare the `theme` and `packages` keys by hand and leave every other key untouched.

See `../README.md` for how `omo.jsonc` reaches the live directory.
