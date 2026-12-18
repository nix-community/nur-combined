# OMO agent settings (reference copy)

`settings/omonative/agent/settings.json` records the stable Pi-family preferences that the live `~/.config/opencode/.omo/agent/settings.json` should keep: `theme` and the `packages` list (`omniroute-pi-ext-integration`, `pi-subagents`). Nothing applies this directory. `agent-ctrl apply omonative` (since 1.0.1) writes only `AGENTS.md`, `prompts/`, `skills/`, `agents/` and `mcp.json` under the live agent directory, never `settings.json`, and `apply pi` no longer reads a settings file from this repository.

Do not run `agent-ctrl apply omonative` against the live `~/.omo/agent`: `~/.omo/agent/skills` and `~/.omo/agent/prompts` are symlinks into `~/.pi/agent`, so an apply would write into the Pi tree and change what `apply pi` manages.

The live file also holds session-local state: `lastChangelogVersion`, `changelogSeen`, `tipsHistory`, `tuiMode`, `defaultProvider`, `defaultModel`, `favoriteModels`, `modelThinkingLevels`, and `modelLastOnThinkingLevels`. Never copy the reference over it. To reconcile the two, compare the `theme` and `packages` keys by hand and leave every other key untouched.

See `../README.md` for how the rest of `settings/omonative/` reaches the live directory.
