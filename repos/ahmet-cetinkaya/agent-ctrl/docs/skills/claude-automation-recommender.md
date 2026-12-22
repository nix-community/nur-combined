# claude-automation-recommender

## Source

- Upstream: https://github.com/anthropics/claude-plugins-official/tree/main/plugins/claude-code-setup (commit 03ee161f621d745fa84a4b88e935cebdbf446fd3, retrieved 2026-12-17, Apache-2.0).
- Copied verbatim: `skills/claude-automation-recommender/` (`SKILL.md` and five `references/` files). The plugin `LICENSE` is kept inside the skill directory.
- No local modifications at import time.

## Behavior

Read-only. It scans a project and suggests one or two hooks, subagents, skills, plugins and MCP servers per category. It writes nothing.

## Use with `profile-picker`

`profile-picker` handles what the catalog covers and calls this skill for the rest. Its suggestions are inputs for a profile or a settings change that the owner reviews, not installs.

## Not changed

Its text suggests `claude mcp add` and `.claude/` paths. Those lines are advice to the user; the skill itself cannot run them.

## Local modifications

Repeat these after a re-vendor: `tools:`, which Claude Code ignores in a skill, became `disallowed-tools: Edit Write NotebookEdit`, and `--mcp-debug` became `--debug='mcp'`, also in `references/mcp-servers.md`.
