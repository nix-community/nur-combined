# opencode executor (GitHub Actions)

`.github/workflows/opencode.yml` runs opencode on a target repository. The
homepage worker owns orchestration (repo weights, agent selection, prompt
assembly, session rows). This repository owns execution.

## Contract

The homepage dispatches:

```http
POST /repos/lucasew/nixcfg/dispatches
{
  "event_type": "opencode",
  "client_payload": {
    "session_key": "oc-...",
    "repo": "lewtec/homepage",
    "prompt": "...",
    "title": "🧹 Janitor: lewtec/homepage",
    "base": "main",
    "branch": "feat/x",
    "pr_number": 42,
    "model": "deepseek-v4-pro",
    "agent": "Janitor"
  }
}
```

Only `repo` and `prompt` are required. `branch` + `pr_number` describe an
existing PR (the worker advances `branch` and comments on the PR). Without them
the worker commits to `agent/<session_key>` and opens a new PR.

The homepage `/oc` command sets both for same-repo PRs. Fork PRs cannot be
pushed with the App token, so the worker leaves `branch`/`pr_number` empty and
the run produces a new agent branch/PR in the target repo instead.

## Delivery

The job holds **no GitHub write token**. It reports what changed to homepage:

1. `git add --all` the worktree (vendored `skills/`, `.agents/`, `.claude/`,
   `.jules/`, `tmp/` and `install-mise.sh` are ignored), then read
   `git diff --cached --name-status --no-renames -z <base_commit>`. Diffing
   against the base commit (not `HEAD`) keeps changes the agent committed
   during the run.
2. POST a JSON manifest to `${HOMEPAGE_BASE_URL}/api/opencode/callback`:
   `session_key`, `repo`, `base_commit`, `base`, `branch`, `pr_number`, `title`,
   `summary`, `model`, `run_url`, and `files` (`{path, mode, content_base64}` or
   `{path, deleted: true}`).
3. Sign the exact body with `HOMEPAGE_AGENT_SECRET`
   (`X-Opencode-Signature: sha256=<hex>`).

The homepage worker then, with its GitHub App token:

- creates blobs, a tree based on `base_commit`, a commit, and updates/creates the
  branch;
- comments on the session PR when `pr_number` is set, otherwise opens an agent
  PR against `base`;
- updates the D1 session row (`delivered`, `head_commit`, `pr_url`), and rejects
  callbacks for `.github/workflows/**` changes.

A replayed callback for an already-delivered session returns the stored result
without touching GitHub.

## Toolchain

The workflow never trusts the caller's environment; it builds its own:

1. The `actions/checkout` above checks out the **target** repository into
   `$GITHUB_WORKSPACE`. Its token is minted with `"mode": "read"` (contents and
   metadata read only) and is not persisted in the git config
   (`persist-credentials: false`); the opencode step never sees it.
2. A separate throwaway nixcfg clone is fetched into `$HOME/.dotfiles` at
   `${GITHUB_SHA}` — the commit that defines the running workflow — so tooling
   and workflow always match.
3. `bash "$HOME/.dotfiles/setup"` bootstraps modot from GitHub Releases into
   `~/.local/{bin,share/modot}`. No Nix, home-manager or pre-existing dotfiles
   are required.
4. The run goes through modot's lazy tool resolver:

   ```bash
   "$HOME/.local/bin/modot" open lazy --home --bin opencode opencode -- run ...
   ```

   modot reads `modot.cue` + `modot.lock.json` and installs/runs the opencode it
   already manages (`~/.local/share/modot/tools/...`). The workflow hardcodes no
   version, download URL or shim.

`.github/OPENCODE.md` is the only workflow-specific file; the rest is the
nixcfg tree modot already knows how to read.

## Provider

The job writes `~/.config/opencode/opencode.json` with a direct OpenCode Go
provider, so it does not depend on any local `aperture`/`whiterun` setup:

```json
{
  "$schema": "https://opencode.ai/config.json",
  "model": "opencode-go/<model>",
  "providers": {
    "opencode-go": {
      "name": "OpenCode Go",
      "env": ["OPENCODE_API_KEY"],
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": { "baseURL": "https://opencode.ai/zen/go/v1" }
    }
  }
}
```

The provider reads `OPENCODE_API_KEY` from the environment (the `env` list);
the key never lands in the config file. Model ids and limits are discovered
from the Go endpoint at runtime.

## Session state

The session key is also the actions/cache prefix:

- restore: `opencode-session-<session_key>-` (newest match)
- save: `opencode-session-<session_key>-<run_id>-<run_attempt>`

`~/.local/share/opencode` (SQLite session/project state) and
`~/.cache/opencode` are cached with explicit `actions/cache/restore` +
`actions/cache/save`, so the state is saved even when opencode fails. The run
uses `--session ses_<session_key>` (opencode requires ids to start with `ses`),
so a dispatch with the same session key continues the restored conversation and
trace, and creates it on the first run.

## Secrets and variables

Repository secrets:

- `LEWGH_TOKEN` — purpose JWT minted at homepage Admin → lewgh. Mints the
  read-only target-checkout token via `POST /api/auth/github-token`
  (`"mode": "read"`).
- `OPENCODE_API_KEY` — OpenCode Go/Console key (`oc_sk_...`).
- `HOMEPAGE_AGENT_SECRET` — HMAC secret shared with the homepage worker; used
  only to sign the delivery callback.

The mint token is **not** passed in the payload. `workflow_dispatch` inputs and
`repository_dispatch` payloads are visible to repository readers; the token can
mint installation tokens for every installed repo, so it stays a secret.

Repository variables (optional):

- `LEWGH_BASE_URL` — default `https://lew.tec.br`
- `HOMEPAGE_BASE_URL` — callback origin, default `https://lew.tec.br`
- `OPENCODE_MODEL` — default `deepseek-v4-pro`

The opencode version is modot's: no version variable exists here.
`OPENCODE_API_KEY` is read from the environment by the `opencode-go` provider
(`env: ["OPENCODE_API_KEY"]` in the generated config); the job writes only
`model: opencode-go/<id>` and the provider block (no key) to `opencode.json`.

## Manual runs

`workflow_dispatch` takes the same fields as `client_payload`, so a run can be
started from the Actions UI with `repo`, `prompt`, and optionally
`branch`/`pr_number`/`session_key`/`model`.

## Prerequisites

- The GitHub App must be installed on `lucasew/nixcfg` (to receive the
  dispatch) and on every target repo (target checkout token + homepage
  delivery).
- `LEWGH_TOKEN` must be a current purpose JWT. Rotate it when revoking the row
  in homepage admin.
- `HOMEPAGE_AGENT_SECRET` must match the homepage worker secret of the same name.
- This workflow must exist on the default branch; GitHub only runs
  `repository_dispatch` handlers from there.
