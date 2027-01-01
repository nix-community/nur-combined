# Claude settings

This directory holds the Claude Code configuration that `agent-ctrl apply claude` puts on the machine.

| File | Purpose |
| --- | --- |
| `settings.json` | Becomes `~/.claude/settings.json`: permissions, auto mode rules, environment, hooks, and status line. |
| `launcher.sh` | Starts `claude`. The `claude` function in `zsh/common.zshrc` calls it. It adds `--allow-dangerously-skip-permissions`, so Shift+Tab can switch a session to bypass mode. A session still starts in auto mode. |
| `notify.sh` | Desktop notification that the Notification and Stop hooks call. |
| `strict/` | `claude-strict`: the same auto mode with the Bash sandbox on. See its README. |

### ACBrain hooks

`SessionStart`, `UserPromptSubmit`, and `SessionEnd` run the ACBrain vault scripts in `_system/scripts/hooks/` with Bun. `SessionStart` and `UserPromptSubmit` check that the script exists in `$CLAUDE_PROJECT_DIR` and otherwise exit 0, so they act only inside the vault. `SessionEnd` runs the script from `${SECOND_BRAIN_DIR}` in every project. `agent-ctrl apply` fills the variable from `.env` when it writes `~/.claude/settings.json`; it is not a runtime environment variable, so write it with braces. If the script is not found, the hook exits 0 and records nothing.

| Hook | Script | Effect |
| --- | --- | --- |
| `SessionStart` | `session-context.mjs` | Prints the session ID, the vault companion files (`_system/Core.md`, `Kurallar.md`, open `Threads.md` items), and the newest session note from `_system/Oturumlar/` into the session context. Starts a background search index sync. |
| `UserPromptSubmit` | `prompt-context.mjs` | Searches the vault FTS5 index (`~/.cache/acbrain/`) for the prompt. Adds at most 3 strongly matching passages (2,000 characters). A passage is added once per session. |
| `SessionEnd` | `session-summary.mjs` | Detaches a worker that writes a pending session note with `claude -p`, then starts the daily concept compile. Vault sessions go to `_system/Oturumlar/`. Sessions in other projects go to `_system/Oturumlar/Projeler/<project>/`: the summary keeps only portable knowledge and the user's working preferences, and omits company, customer, and person names, hosts, paths, and code. Emails and private IPs are masked before the model sees the transcript. It skips short sessions and sessions that already have a note with the same `session:` ID. |

The `claude -p` child runs outside the vault with `ACBRAIN_CHILD=1`, `--setting-sources local`, `--strict-mcp-config`, and `--no-session-persistence`. The child therefore loads none of these hooks, and the notification hooks do not fire for it. Events are logged without content to `~/.cache/acbrain/agent.log`.

`settings.json` is strict JSON: Claude Code reports a comment or a trailing comma as a settings error. The reasons for each rule are in this document. The `$schema` key points to the published schema, so an editor can complete and check the keys.

## Guard model

Sessions start in auto mode (`permissions.defaultMode: "auto"`) with the Bash sandbox off. A classifier model reviews each action that no rule decides, and blocks it when it goes beyond the request. No tool needs its own grant, so a new project or tool needs no change here.

The guards, in the order Claude Code applies them:

1. **`permissions.deny`.** `Read(...)` rules block the Read tool from credential files, `.env` files that hold values, `~/.claude.json`, the NuGet config, .NET user secrets, and the shell history. A deny rule holds in every mode and is evaluated before the classifier. Five rules, `Read(./.env*)` and `Read(*/.env*)` down to `Read(*/*/*/*/.env*)`, cover the `.env` files. They also block `.env.example`, `.env.sample`, and `.env.template`; ask the user for their content when a session needs the settings a project expects. The rules stop at a depth because, on Linux, Claude Code expands each deny rule into sandbox paths before every sandboxed Bash command, with no cache ([claude-code#84681](https://github.com/anthropics/claude-code/issues/84681)): one `**` glob makes it walk the whole working tree. The sandbox therefore covers `.env` files up to four folders below the start folder. Deeper files stay refused to the Read tool, to Grep, and to a command that names them, but a sandboxed `grep -r` or a disguised path reaches them. The rules count from the start folder only: in an added directory they refuse the Read tool, Grep, and a command that names the file, but not `grep -r` or a disguised path; a directory that was not added is not covered at all. The single glob behaved the same. Start sessions in the project folder, not a parent of many projects.
2. **`permissions.ask`.** A few actions always ask, in every mode: `gh secret`, `gh auth token`, deleting a repository or a release, `gh pr merge`, `agent-ctrl apply`, and edits to `settings/claude`, `~/Configs/zsh`, and `~/Configs/nixos/modules/apps/ai`.
3. **The classifier.** `autoMode.classifyAllShell` is `true`, so every shell command goes to the classifier and no allow rule lets one skip it. `settings.json` has no Bash allow rules.
   - `autoMode.soft_deny` keeps the built-in rules (`"$defaults"`) and adds two: reading a credential file through a shell command, and printing the environment or a secret variable. The built-in rules already block running code from a URL (`curl | bash`), sending data to untrusted hosts, force pushes, persistence in shell profiles, production deploys, and changes to Claude's own configuration.
   - `autoMode.environment` keeps the built-in entries and adds one: the machine runs without a sandbox and holds real credentials. It names no organization, project, or address; the built-in entries already trust the repository a session starts in and its remotes.
4. **`GIT_ALLOW_PROTOCOL=https:ssh`** in `env`. Git then refuses a local path or `file://` remote, which could run a command through `--upload-pack`. The cost is that `fetch`, `pull`, and `clone` from a local path stop working.

Run `claude auto-mode config` to see the effective rules, and `claude auto-mode critique` for feedback on the custom ones.

## Environment

| Variable | Effect |
| --- | --- |
| `ASPIRE_CLI_START_TIMEOUT=600` | `aspire run` waits up to 600 s, not 120 s, for the AppHost to connect. The wait does not count the build. |
| `GIT_ALLOW_PROTOCOL=https:ssh` | See the guard list above. |
| `PYTHONSAFEPATH=1` | Python does not import from the script directory or the current directory first. |

## Known limits

- **A shell command can read a credential file.** The Read tool deny does not cover `cat`. Only the classifier stops it, and Anthropic states that the classifier "doesn't replace an operating-system control such as sandboxing".
- **Secret environment variables are visible to commands.** Without the sandbox, `credentials.envVars` does not apply, so the gateway token is in the environment of every command. The classifier blocks printing it.
- **Bypass mode turns the classifier off.** The launcher makes it selectable with Shift+Tab, and a session never starts in it. Switch to it only for a task that needs it, and switch back afterwards. In bypass mode only the `permissions.deny` and `permissions.ask` rules still guard the session.
- **Untrusted code needs other isolation.** For a downloaded repository or a pull request from outside, start `claude-strict` instead of `claude`, or use a container.

## Changing the policy

1. Edit `settings.json`.
2. Run `jq empty settings.json` and, after an `autoMode` change, `claude auto-mode config` to confirm that `"$defaults"` still pulls in the built-in rules.
3. Apply with `agent-ctrl apply claude --override --no-prompt`, without `--path`, as a command on its own.
