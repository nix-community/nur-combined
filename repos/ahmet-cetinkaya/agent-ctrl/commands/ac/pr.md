---
name: ac:pr
description: "Check the branch, then push it and open a draft pull request with the GitHub CLI."
argument-hint: "[base-branch]"
---

# `/ac:pr` — Create Pull Request

**Goal:** Run a comprehensive pre-submission analysis and create a **draft** Pull Request from the current branch to the target branch, using the GitHub CLI (`gh`).

Applies the **`git-workflow`** skill for branch-naming, commit, push, and PR-description conventions, and **`technical-writing`** for the PR body text.

## Usage

```bash
/ac:pr [base-branch]   # base defaults to main; the PR is always a draft
```

Parse arguments: the first non-flag token is the **base branch** (default `main`).

---

## Phase 0 — ARCHIVE SWEEP

Run the [legacy check](../../skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout) first; if it stops, stop the command. Then apply the Archive section of the [run-state contract](../../skills/plan-execution/references/run-state.md) to the finished items in `.agents/work/`.

Use an item's `branch` value only if it matches `^[A-Za-z0-9._/-]+$`, and pass it single-quoted. Otherwise skip the item and report it as `unsafe branch name`. Make one standalone call per distinct `branch` of finished items:

```
gh pr list --head '<branch>' --author '@me' --state merged --json number,mergedAt
```

Each `gh` call runs alone, with no pipe, chain, redirect, or `$(...)`.

- Archive an item to `.agents/archive/<YYYY>/<id>/` only when a returned PR's `mergedAt` is later than the item's `updated_at`, compared as UTC instants.
- Report every item in `.agents/work/` that is not archived, with one reason: `not finished`, `no branch`, `unsafe branch name`, `no merged PR`, `merged before updated_at`, `evidence not ignored`, or `archive exists`, using the first reason in this list that applies.
- If `gh` is unavailable or unauthenticated, skip and report the whole sweep; Phase 1 then stops on its `gh` check.
- The sweep never writes to the remote.

---

## Phase 1 — VALIDATE (fail-fast)

Identify the **source branch** (current HEAD) and **base branch**. Then check, stopping on the first hard failure:

```bash
git branch --show-current
git status --short
git log origin/<base>..HEAD --oneline
git log --format='%h %s' origin/<base>..HEAD --extended-regexp --grep='^(fixup!|amend!)'
gh pr list --head '<branch>' --json number
git fetch origin <base>
git diff --name-only --diff-filter=A origin/<base>...HEAD -- specs/changes docs/adr
git ls-tree -r --name-only origin/<base> -- specs/changes docs/adr
git merge-base --is-ancestor <revision> HEAD
git diff --name-only <revision> HEAD -- . ':(exclude)specs' ':(exclude).agents/work' ':(exclude).agents/archive'
```

Run each `git` call standalone.

| Check | Condition | Action if failed |
| --- | --- | --- |
| `gh` available & authed | `gh auth status` ok | **STOP**: install <https://cli.github.com/> / run `gh auth login`. |
| On a feature branch | current branch ≠ base | **STOP** if on base: "Switch to a feature branch first." |
| Clean working dir | no uncommitted changes; run state under `.agents/work/` and `.agents/archive/` does not count | **STOP**: "Uncommitted changes — commit or stash first." |
| Has commits ahead | `git log origin/<base>..HEAD` not empty | **STOP**: "No commits ahead of `<base>`. Nothing to PR." |
| No pending fixups | no local `fixup!` or `amend!` commits | **STOP**: request confirmation to autosquash local fixups, rerun checks, then continue. |
| No existing PR | `gh pr list --head <branch>` empty | **STOP**: "PR already exists: #<n>." Open it in the browser as Phase 5 says. |
| Spec and ADR numbers | no `<NNNN>-<slug>` that `--diff-filter=A` adds reuses a number that `ls-tree` lists in the same space with a different slug: spec changes across `specs/changes/active/`, `archive/`, and `parked/`, or ADRs in `docs/adr/`; a missing `origin/<base>` fails as for "Has commits ahead" | **STOP**: name both paths and propose a number above the highest in both the local tree and the `ls-tree` output. On the user's confirmation, renumber per the spec contract's Layout rule (an ADR: rename the file and rewrite its citations); the user commits, then reruns `/ac:pr`. |
| Test gate | repo test command passes (`npm test`, `pytest`, …) | **STOP** with the failure output. |
| Spec lifecycle | every spec-linked work item on this branch with a `completed` plan has its ship step in HEAD, and the change it delivers has no lifecycle drift (work-planning spec contract) | **STOP**: name the spec and the missing step; run the ship step through `/ac:implement <plan>`, commit, and rerun. |
| Verification summary | for every spec-linked work item on this branch with a `completed` plan: the change has a [verification summary](../../skills/work-planning/references/spec-contract.md#verification-summary) that is neither missing nor stale (from the project root, `git merge-base --is-ancestor` succeeds and the `':(exclude)specs' ':(exclude).agents/work' ':(exclude).agents/archive'` diff prints nothing, both with the summary's Revision), and the latest `reports/*-verify.md` of the work item, when one exists, has the exact line `Verdict: READY` | **STOP**: name the change and its plan; commit the change, run `/ac:verify <plan>`, commit the summary, and rerun. |
| No merge conflicts | `git merge-tree` dry-run vs `<base>` is clean | **STOP** and list conflicting paths. |

**Branch naming policy:** validate the source branch against `^(feat|fix|docs|style|refactor|perf|test|chore)\/[\w-]+$`. If it doesn't match, **WARN** but do not abort. Pass the branch name to a command single-quoted, and **STOP** when it does not match `^[A-Za-z0-9._/-]+$`.

For work that the Verification summary row does not cover, run `/ac:verify <scope>` on the final committed state, for a deeper readiness gate than the test command alone, and stop on `NOT_READY` or `INCONCLUSIVE`. The scope is `.`. It may instead be the paths that the commits of the branch changed, taken from `git diff --name-only --diff-filter=d origin/<base>...HEAD` (deleted paths left out), each written with a leading `./` so that none is read as a plan or a spec. This run never goes without an argument. Use only the verdict of that run: its Next Step does not end this command, and a `/ac:verify <plan>` that its Summary line names for a plan that the row already passed is not run. For a work item that the row covers, the row is that gate: `/ac:pr` does not run `/ac:verify` itself, because that run would rewrite the summary and leave the working tree unclean.

---

## Phase 2 — DISCOVER

### PR template

Search in order; if found, use its structure for the PR body:

1. `.github/PULL_REQUEST_TEMPLATE/` (if multiple, list and let the user choose, else `default.md`)
2. `.github/PULL_REQUEST_TEMPLATE.md`
3. `.github/pull_request_template.md`
4. `docs/pull_request_template.md`

### Commit & file analysis

```bash
git log origin/<base>..HEAD --format="%h %s" --reverse
git diff origin/<base>..HEAD --stat
git diff origin/<base>..HEAD --name-only
```

- **Title**: Conventional Commit format (`feat: …`, `fix: …`). Single commit → use its message; multiple → dominant type. **Report any non-compliant commit messages** in the final feedback.
- **Change summary**: group commits by type/area; categorize files (source, tests, docs, config, migrations).

### Planning artifacts

Reference the plans of work items whose `state.json` `branch` equals the head branch (`.agents/work/<id>/plan.md`), summarized in the body, plus any repository-specific product or design documents the branch implements. Link the committed `design.md` and verification summary of each spec-linked change the branch delivers; they need no summary in the body.

---

## Phase 3 — PUSH

> Need to stage/commit pending work or craft a Conventional-Commit message first? Use the `git-workflow` skill in `COMMIT` mode before this phase. `/ac:pr` assumes commits already exist.

Before the branch's first push, apply the `git-workflow` skill's commit guidance. If local `fixup!`/`amend!` commits exist, autosquash them into their targets, inspect the rewritten history, and rerun relevant checks, but obtain explicit user confirmation before the rebase. Never autosquash a published branch from this command.

```bash
git push -u origin HEAD
```

If the push fails because the remote branch has commits that the local branch lacks, **STOP**. Report those commits (`git fetch origin`, then `git log HEAD..'origin/<branch>'`) and let the user decide. This command does not integrate, replace, or force-push published commits: that is a separate request under the `git-workflow` skill's REBASE mode. On any other push failure, **STOP** and report its output.

---

## Phase 4 — CREATE

**Body** — if a template was found, fill each section (keep all sections; mark "N/A" rather than deleting). Otherwise use the structure below.

Use GitHub alert blocks when they clarify skimmable PR context: `NOTE` for useful context, `TIP` for optional success guidance, `IMPORTANT` for required reviewer/user information, `WARNING` for immediate risk, and `CAUTION` for negative consequences. When the latest `reports/*-verify.md` of a work item whose `state.json` `branch` equals the head branch lists `WAIVED` checks, list each one (criterion, check, owner, date, reason) in the `IMPORTANT` alert under What. When that work item has no `reports/*-verify.md`, take them from the `check` events with status `WAIVED` in its `ledger.jsonl`, with the check, owner, date, and reason that each event records.

Write the body in the language of the repository's pull requests and keep technical terms in English. State each fact once. Process notes, such as commit hashes and review history, stay out of the body.

Use Mermaid diagrams when they make architecture, data flow, state transitions, or rollout sequencing easier to review than prose alone.

```markdown
## 🧭 Context

### What

[The change and its blast radius in one or two sentences, from the commit messages and branch name.]

> [!IMPORTANT]
> **Open items**
> - [What someone must still do or decide before merge or release, and unverified behavior; link to [Risk / rollback](#user-content-risk) when it explains one. Omit the alert when there is nothing open.]

### Why

[The problem or need behind it.]

### Related [optional]

Always a Markdown list — one reference per line, never inline prose or a comma-separated run. Use the closing keyword that matches the relationship, and keep one item per issue/PR even when several share a keyword.

- Closes #N
- Fixes #N
- Relates to #N
- Related PR: #N

Omit the whole section when there is nothing to link. Do not link this PR to itself.

## ⚙️ Implementation Details

### How

[Key changes, one bullet each.]

<details>
<summary><b>Design decisions</b></summary>

[Rejected alternatives and the reasons for the less obvious choices. Omit when there are none.]

</details>

### Test plan

| Check | Result |
| --- | --- |
| [check] | [✅ result, 🟡 passed earlier but not repeated after the last commits, or ❌ not run or failed. Mark ✅ only what ran and passed on the delivered state.] |

<details>
<summary><b>Test details</b></summary>

[Scenarios, setup, what was mocked, and what to check after release. Omit when the table says enough.]

</details>

<a name="risk"></a>

### Risk / rollback [optional]

[Unverified assumptions, known limits, rollout concerns, and how to revert. Never fold this into `<details>`. Omit the anchor and the section when there is no behavior, data, or deployment risk, and drop the link to it.]

## 📋 Checklist for Reviewer

- [ ] [A decision specific to this PR that the reviewer should confirm; one line each.]
```

**Create:**

```bash
gh pr create --base <base> --title "<title>" --body "<body>" --draft
```

- **Draft:** pass `--draft`; marking the PR ready is the user's own step (Phase 6).
- **Labels:** map branch prefix → label (`feat/`→`enhancement`, `fix/`→`bug`, …); apply if the label exists in the repo.
- **Assignee:** `--assignee @me`.
- **Reviewers:** if a `CODEOWNERS` file exists, assign the relevant owners; otherwise skip (do not invent a reviewer).

---

## Phase 5 — VERIFY

```bash
gh pr view --json number,url,title,state,baseRefName,headRefName,additions,deletions,changedFiles
gh pr checks --json name,status,conclusion
```

Run each call alone. A non-zero exit from `gh pr checks` (no checks yet, pending, or failing checks) does not fail this phase; report its output and exit status in Phase 6.

Once `gh pr view` confirms the draft PR, always open it in the user's browser with `gh`, which works the same on every platform (it uses `GH_BROWSER`, `BROWSER`, `gh config get browser`, or the system default):

```bash
gh pr view <number> --web --repo <owner>/<repo>
```

Pass `--repo`, so the call does not depend on the shell's working directory; run outside a repository, `gh pr view` without it fails. Open it only after creation is confirmed, never for a PR that was not created. When the "No existing PR" check stops on an existing PR, open that PR the same way. Skip it only when the session has no display (a remote or headless session); then say so and print the URL. If the command exits non-zero, do not retry; report its error and print the URL.

---

## Phase 6 — REPORT

```
PR #<number>: <title>   [draft]
URL: <url>
Branch: <head> → <base>
Changes: +<additions> -<deletions> across <changedFiles> files
CI Checks: <status summary | "pending" | "none configured">
Artifacts referenced: <any plans/specs linked in the body>
Non-compliant commits: <list, or "none">
Archived: <.agents/archive/<YYYY>/<id>/ paths, or "none">
Archive skipped: <items with reasons, or "none">
Spec drift: <specs the branch touches but does not deliver that have lifecycle drift, or "none">

Next:
  gh pr view <number> --web --repo <owner>/<repo>   → reopen in browser (already opened once in Phase 5)
  /ac:review pr               → review the PR
  /ac:pr-feedback             → address incoming review feedback
  gh pr ready <number>        → mark ready when checks pass
```

If aborted, state the specific reason (e.g., **Tests Failed**, **Merge Conflicts**, **PR Exists**) with the relevant output.

## Next Step

After the report block, close the turn by naming the single best next command:

- Draft PR created, checks pending or green → `/ac:review pr` for an independent pass
- Reviewers left feedback → `/ac:pr-feedback`
- Push stopped because the remote branch has other commits → report them and stop
- Validation stopped on the Spec lifecycle row because a ship step did not run → `/ac:implement <plan>`, which runs only the ship step; then commit and rerun `/ac:pr`
- Validation aborted on another failing gate, other than the Verification summary row → `/ac:fix <failing check>`, then rerun `/ac:pr`
- Validation stopped on the Verification summary row → `/ac:verify <plan>` for the plan the row names, after the change is committed; then commit the summary and rerun `/ac:pr`
- Checks green and review clean → tell the user to run `gh pr ready <number>` themselves

Name exactly one recommendation. Never mark the PR ready, merge, or deploy.

Under the recommendation, add a `/goal` line as the [next-step reference](../../skills/plan-execution/references/next-step.md) defines, matching the recommendation, for example:

- `/ac:review pr` → `/goal /ac:review pr reports approve or approve-with-nits`
- `/ac:pr-feedback` → `/goal every actionable comment on PR <number> is addressed and /ac:verify reports READY`
- `/ac:verify <plan>` → `/goal /ac:verify <plan> reports READY and writes the verification summary`, set after the user commits when the tree has uncommitted changes
- `/ac:implement <plan>`, for a ship step that did not run → `/goal the change of <plan> is shipped and /ac:verify reports READY`
- `/ac:fix` → `/goal <failing check> passes and /ac:verify reports READY`

The ready-for-review step is the user's, so it gets no `/goal` line.

---

## Edge Cases

- **Large PR (>20 files):** warn about size; suggest splitting if logically separable.
- **Multiple PR templates:** list them and ask the user to choose.
- **Force push:** never from this command; a rewrite of published history is a separate, authorized request.

## Boundaries

- The command authorizes pushing the current branch and creating a **draft** PR. It does not authorize merge, release, deploy, marking ready, or rewriting published history.
- The command's only local changes, apart from the records of a `/ac:verify` run it starts, are the archive sweep's move of finished, merged work items under `.agents/` and, each only on the user's confirmation, an autosquash of unpushed fixups and a renumber after a number collision. The sweep only reads merge state from the remote.
- Never bypass hooks, force-push, or push when validation or the readiness gate is not clean.
