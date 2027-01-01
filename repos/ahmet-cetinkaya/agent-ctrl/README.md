# agent-ctrl configuration

This is the source catalog applied by [agent-ctrl](https://github.com/ahmet-cetinkaya/agent-ctrl) to Claude Code and OpenCode. It is a deliberately small, provider-neutral engineering core rather than a restoration of the legacy catalog.

## Inventory

- `agents/`: 7 coordinated `ac-*` agents.
- `commands/ac/`: 12 explicit workflow commands: `spec`, `plan`, `plan-review`, `implement`, `verify`, `review`, `fix`, `research`, `doc`, `changelog`, `pr`, and `pr-feedback`.
- `skills/`: 15 skills — fourteen with a short routing contract and focused references, plus `skill-creator` vendored from anthropics/skills (see `docs/skills/skill-creator.md`).
- `rules/`: 4 shared rules, `safety.md`, `clean-code.md`, `shell.md` and `time-tracking.md`.
- `profiles/`: 39 optional language, framework, platform, and domain profiles, applied per project; see `docs/profiles/README.md`.
- `mcps/`: existing MCP definitions, applied globally. The AFFiNE servers are not here: they are local-scoped to the ACBrain project (`projects["/home/ac/Documents/ACBrain"].mcpServers` in `~/.claude.json`) so only sessions in that vault load them.
- `settings/claude/`, `settings/opencode/`, `settings/codex/`, and `settings/antigravity/`: platform-specific settings copied by apply. `settings/omonative/`: the OmO Native `omo.jsonc`, symlinked (not apply-copied) into `~/.config/opencode/.omo/`.
- `docs/`: composition indexes and one provenance record per executable artifact. Documentation is kept outside scanned artifact directories.

## Entry points

Ordinary natural-language sessions start with `lead`. It handles small, known work directly and routes specialized work only when needed. Explicit checkpoints are available as `/ac:spec`, `/ac:plan`, `/ac:plan-review`, `/ac:implement`, `/ac:fix`, `/ac:research`, `/ac:review`, `/ac:verify`, `/ac:doc`, `/ac:changelog`, `/ac:pr`, `/ac:pr-feedback`, and `/ac:status`, which reports where the current work stands.

Durable plans live at `.agents/work/<slug>/plan.md`, independent of either provider's private state directories. `/ac:plan` writes `status: draft` but never implements it; only explicit approval changes it to `status: approved`. `/ac:implement` starts approved plans, resumes recorded in-progress or resolved-blocked plans, rejects draft/completed/ambiguous plans, and executes clear scoped requests without committing or pushing. Runtime state — resume pointer, notepad, ledger, and captured evidence — lives in the same work folder, and plan-less work uses `.agents/work/<YYYYMMDD>-<scope-slug>/`. Finished work is archived to `.agents/archive/<YYYY>/<id>/` by the start-of-run sweep of `/ac:pr` once its PR is merged. `.agents/work/` and `.agents/archive/` are git-ignored by default; a project may track them, but keeps `.agents/work/*/evidence/`, `.agents/work/*/reports/`, `.agents/archive/*/*/evidence/`, and `.agents/archive/*/*/reports/` ignored. Durable design (`design.md`, `data-model.md`, `contracts/`) lives beside the spec under `specs/changes/`. Projects on the earlier layout must be migrated by hand first, as described in [Migrating from the legacy layout](skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout).

Spec-driven work is optional and adds one artifact upstream of the plan. `/ac:spec` writes a behavior spec (EARS requirements, Given/When/Then scenarios, measurable success criteria) to `specs/changes/active/<NNNN>-<slug>/SPEC.md`; re-running it on the draft asks targeted clarifying questions. After explicit approval, `/ac:plan <spec>` derives the plan with a traceability table, `/ac:plan-review` checks spec coverage, `/ac:implement` records deviations in the spec instead of silently changing requirements, and `/ac:verify` demands evidence per criterion. Files under `specs/` are system description (`SPEC.md`, `data-model.md`, `contracts/`) or change record (`design.md`, `checklists/`, `verification.md`). On ship the change's system description merges into the living spec at `specs/living/<capability>/SPEC.md` and its folder, and the change directory, with its change record, is archived.

## Delegation graph

- `lead` may call planner, executor, worker, explorer, researcher, or advisor. It writes `/ac:plan` plans, runs `/ac:implement` plans, and runs the `/ac:fix` loop itself, dispatching workers only for parallel task batches.
- `planner` writes `/ac:spec` specs and may call explorer, researcher, or advisor only.
- `executor` serves the `/ac:verify` gate and `/ac:pr-feedback` fixes, and may call worker, explorer, researcher, or advisor only.
- `worker`, `explorer`, `researcher`, and `advisor` are leaves and never delegate.
- No child calls back to `lead`; the graph has no cycle.

Review depth is risk-based. Correctness and scoped verification remain mandatory, while independent advisor review is added for security, authentication, sensitive data, schema or migration, shared API, CI, and critical user-facing changes. Verification is fail-closed: missing evidence cannot produce `READY`. Project-defined quality gates take precedence; there is no global coverage percentage or blanket language policy.

## Apply and inspect

Run catalog inspection from this directory:

```bash
agent-ctrl agent ls .
agent-ctrl command ls .
agent-ctrl skill ls .
agent-ctrl rule ls .
```

`apply` reads the catalog from `~/.agent-ctrl`, which points at this repository. Do not pass `--path` for a live apply: agent-ctrl then reads the catalog from `<path>/.agent-ctrl`, and with `--override` an empty catalog there deletes the live `skills/`, `agents/`, and `commands/`. For OpenCode, `--path` also replaces the target root (`~/.config/opencode` by default).

Try an apply in a throwaway directory before writing to real home configuration. A dry run does not list the files it would write, so inspect a real sandbox apply instead:

```bash
# Claude: AGENT_CTRL_CLAUDE_HOME moves the target; the catalog still comes from ~/.agent-ctrl
AGENT_CTRL_CLAUDE_HOME=/tmp/agent-ctrl-claude agent-ctrl apply claude --override --no-prompt

# OpenCode: --path sets the target root and the catalog parent, so link the catalog into it
mkdir -p /tmp/agent-ctrl-opencode && ln -sfn ~/.agent-ctrl /tmp/agent-ctrl-opencode/.agent-ctrl
agent-ctrl apply opencode --path /tmp/agent-ctrl-opencode --override --no-prompt
```

Then apply to the live target without `--path`, for example `agent-ctrl apply claude --override --no-prompt`. The Claude apply replaces `~/.claude/settings.json` with `settings/claude/settings.json`, dropping preferences Claude Code saved there, and merges only `mcpServers` into `~/.claude.json`. Applying to real home configuration is a separate user-authorized action.

After a command, skill, or agent is renamed or removed in the catalog, a plain apply leaves the old rendered file in place. Apply with `--override`, or remove the old file from the target by hand, for example `~/.claude/commands/ac/<old-name>.md`.

## Claude settings

The Claude settings and the auto mode guard model are described in [settings/claude/README.md](settings/claude/README.md).

## Codex and Antigravity through OmniRoute

Both read the gateway address and token from `.env` (`OMNIROUTE_BASE_URL`, `OMNIROUTE_AUTH_TOKEN`). The copied files hold the token, like `~/.claude/settings.json`. `zsh/common.zshrc` also exports these two values from `.env` into every new shell, for the `omniroute-image` skill; every process started from that shell inherits the token.

- **Codex**: `settings/codex/omniroute.config.toml` becomes `~/.codex/omniroute.config.toml`, a profile. Start it with `codex -p omniroute`. `~/.codex/config.toml` stays untouched, because the Codex apply writes its managed MCP block there. The provider uses `wire_api = "responses"` and `OMNIROUTE_BASE_URL` already ends in `/v1`, so it is used as is.
- **Antigravity**: `agy` has no base URL setting. Its enterprise gateway mode reads `AGY_LLM_GATEWAY_URL`, `AGY_LLM_GATEWAY_API_KEY`, and `AGY_LLM_GATEWAY_WIRE_PROTOCOL` from the environment, so `settings/antigravity/omniroute-agy.sh` exports them and starts `agy`. `agy` accepts a plain `http` gateway only on loopback (1.5.29 ignores another one and then says that it is not logged in), so the script uses `node` to serve a forwarder on a free port of `127.0.0.1` that sends each request to the gateway, with the gateway's `Host` header, and streams the answer back. The forwarder lives as long as `agy` does, and each session has its own. When the gateway does not answer, the script says so and does not start `agy`. Apply copies it to `~/.gemini/omniroute-agy.sh`; the `agy` function in `zsh/common.zshrc` runs it, so `agy` always uses the gateway. It prints a notice that it routes through OmniRoute. `agy-google` starts the original binary with the Google sign-in. Tools do not work in `agy` through any gateway: `agy` sends no tool declarations with wire protocol `openai` ([antigravity-cli #1332](https://github.com/google-antigravity/antigravity-cli/issues/1332)), and OmniRoute's Gemini-native `/v1beta` route also loses them. The model can chat but cannot read files, run commands, or call the image subagent; use `agy-google` for agent work. The wire protocol is `openai`: the Gemini-native `/v1beta` route of OmniRoute forwards OpenAI-format bodies upstream and fails. The `openai` protocol works in `agy` itself, not in `agy acp` (JetBrains, Zed). Both stay on each tool's own models, served by the OmniRoute account pool: `cx/*` for Codex and `agy/*` for Antigravity. The launcher defaults to `agy/gemini-4-hydrogen-sonar` and lists the allowed models in `AGY_LLM_GATEWAY_MODELS`; `--model` overrides the default. List what the pool serves with `curl -s "$OMNIROUTE_BASE_URL/v1/models" -H "Authorization: Bearer $OMNIROUTE_AUTH_TOKEN" | jq -r '.data[].id' | grep '^agy/'`.

## Claude and OpenCode coexistence

Claude and OpenCode both default to `lead`, and the shared catalog is rendered by agent-ctrl. OpenCode reaches the OmniRoute models through the local plugin `settings/opencode/omniroute-plugin/`; the API key is the `omniroute` credential stored by `opencode auth`. Delegating source agents use Claude's backward-compatible `Task` alias; agent-ctrl renders the OpenCode tool map in lowercase.

## Model tiers

Agent `models.claude` values are Claude model aliases resolved through the `ANTHROPIC_DEFAULT_*_MODEL` settings: `advisor`, `planner` and `executor` → `opus`, `worker` and `researcher` → `sonnet`, `explorer` → `haiku`, `lead` → `inherit` (the session's main model). Delegating agents omit per-invocation model overrides so these definitions stay authoritative.

Composition and licensing details are indexed in `docs/agents/`, `docs/commands/`, `docs/skills/`, and `docs/rules/`.
