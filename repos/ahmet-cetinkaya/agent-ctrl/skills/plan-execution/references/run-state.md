# Run State

Runtime state makes a plan run resumable after compaction or a new session and keeps an audit trail of what was proven. The plan file stays the source of truth for status and task states; the rest of the work item directory holds only what the plan does not.

## Layout

```text
.agents/work/<id>/
├── plan.md             # planned work only
├── plan.explain.html   # when written
├── research.md         # research notes, when planning researched
├── state.json      # resume pointer and review receipts
├── notepad.md      # append-only learnings handed to later tasks
├── ledger.jsonl    # one event per line
├── evidence/       # captured raw output: logs, responses, screenshots
└── reports/        # verification and code-review records that cite evidence/
```

Every `.agents/` path in this contract, including the legacy check, resolves against the project root: the directory that holds `.agents/`, and `specs/` when the project has specs.

`<id>` is the plan slug (`<slug>`) for planned work, so the plan is `.agents/work/<slug>/plan.md`. Work without a plan file (a direct request, `/ac:fix`, `/ac:pr-feedback`, or a plan-less `/ac:verify` or `/ac:review`) uses `<YYYYMMDD>-<scope-slug>`, so the item is `.agents/work/<YYYYMMDD>-<scope-slug>/`. An item is planned if and only if it contains `plan.md`. A plan slug must not start with an eight-digit date followed by `-`, and must not already exist under `.agents/work/` or `.agents/archive/*/`; the session running `/ac:plan` picks another slug on a collision. `<YYYYMMDD>` is the UTC date. `<scope-slug>` is a short kebab-case name of the scope; a `/ac:verify` of the working state, without an argument or with the scope `.`, uses `working-state`, and work on an archived plan uses the slug of that plan. Same-day plan-less reruns of the same scope on the same branch reuse their directory: the branch of an existing directory is the `branch` of its `state.json`, and a missing `branch` counts as a detached HEAD. A run on another branch writes to `<YYYYMMDD>-<scope-slug>-<branch-slug>`, where `<branch-slug>` is the branch name in lower case with every run of characters outside `[a-z0-9]` replaced by one `-`; a detached HEAD has the branch slug `detached`.

`<stamp>` is the UTC write time in `YYYYMMDDTHHMMSSZ` form. Report names carry the full time so a second run on the same day never overwrites the first, and the form has no colons so it is a safe file name on every platform.

Only the orchestrating agent writes state: the session running `/ac:plan` when it creates a work item, the main session during a `/ac:implement` run or a `/ac:fix` run, the executor during a verification or a `/ac:pr-feedback` run, the main session when it records an owner waiver, during a plan review, a code review, a user-requested migration, or when the user approves a plan, the `/ac:doc` session when it writes `plan.explain.html`, and the `/ac:pr` session during its archive sweep. Workers never write it; they return findings and evidence, and the orchestrator records them. This keeps parallel workers from conflicting on shared files.

Runtime state is git-ignored by default. A project may track `.agents/work/` and `.agents/archive/`, but never the `evidence/` and `reports/` of a work item, because they hold captured output. Before the first write to a work item, check `git check-ignore -q .agents/work/`; when it succeeds, nothing more. When it fails, check `git check-ignore -q .agents/work/<id>/evidence/x` and `git check-ignore -q .agents/work/<id>/reports/x`; when both succeed, nothing more. Otherwise say so once, and recommend either the default, `.agents/work/` and `.agents/archive/` in `.gitignore` (not `.agents/`, because `.agents/skills/` is committed in some runtimes), or, to track work items, the lines `.agents/work/*/evidence/`, `.agents/work/*/reports/`, `.agents/archive/*/*/evidence/`, and `.agents/archive/*/*/reports/`. The patterns are narrow, so a committed `.agents/skills/` keeps folders of these names. Do not edit `.gitignore` unasked.

## `state.json`

```json
{
  "plan": ".agents/work/<slug>/plan.md",
  "branch": "<git branch --show-current>",
  "started_at": "<ISO-8601>",
  "updated_at": "<ISO-8601>",
  "active_tasks": ["<task id>"],
  "stage": "<stage>",
  "review": {
    "round": 1,
    "plan_sha256": "<plan body digest of the reviewed plan>",
    "lanes": {
      "executability": { "verdict": "<verdict>", "at": "<ISO-8601>" },
      "adversarial": { "verdict": "<verdict>", "at": "<ISO-8601>" }
    }
  }
}
```

### Plan body digest

A review receipt's `plan_sha256` covers the plan body: the text after the frontmatter's closing `---` line when the file starts with `---`, otherwise the whole file, so status and approval writes do not change it. For a plan derived from a spec, the digest also covers the linked change's `design.md`, appended to the body, because the plan's technical decisions live there; the main session passes its path as the second argument when the file exists, and a plan without `design.md` keeps the digest of its body alone. The main session computes it, never an agent without a shell:

```text
python3 -I -c "import hashlib,sys;t=open(sys.argv[1],encoding='utf-8').read();p=t.split('\n---\n',1) if t.startswith('---\n') else ['',t];d=''.join(open(f,encoding='utf-8').read() for f in sys.argv[2:3]);print(hashlib.sha256((p[-1]+d).encode()).hexdigest())" <path to plan.md> [<path to design.md>]
```

`/ac:plan-review` records it, and `/ac:implement` compares it with the latest receipt, when one exists, only on `approved → in_progress`.

`plan` is omitted for plan-less work, except an item that plan-reviews, verifies, or code-reviews archived work, which records `.agents/archive/<YYYY>/<id>/plan.md`. `branch` is omitted when the item is created on a detached HEAD.

Whoever creates a work item's directory writes its initial `state.json` at that moment, with `started_at`, `updated_at`, `branch`, `active_tasks`, and (for planned work) `plan`: the session running `/ac:plan` beside `plan.md`, the orchestrating session for plan-less work. An orchestrator that starts or resumes work on an item without `state.json` creates it with the current branch; the search of [Naming a plan](#naming-a-plan) never does. At run start and resume, the session running `/ac:implement` sets `branch` to the current branch when it is missing or different, with no ledger event, and leaves `branch` as it is on a detached HEAD; a plan with phased delivery records its umbrella branch, never a phase branch. Every write to a work item, other than the archive move, also sets its `state.json` `updated_at` to the write time. A plan-less item lists its in-flight work in `active_tasks` from creation and empties it when that work ends; a missing `active_tasks` counts as not finished.

A recorded `.agents/work/<id>/plan.md` that no longer exists resolves to `.agents/archive/*/<id>/plan.md`. A recorded spec path resolves per the work-planning spec contract. Archive moves never rewrite file contents.

On start, an existing `state.json` for an `in_progress` or resolved `blocked` plan is a resume: read it, the plan's task states, the notepad, the ledger tail, and the latest `reports/*-verify.md` when one exists, then continue from the first unfinished task. Never replay completed tasks. When state and plan disagree, the plan wins and the disagreement is recorded as a ledger event.

## Stage

The stage says where one piece of work stands. It is computed from the files on every read; the `stage` field of `state.json` is a copy for a reader of that file, never the source. Every write of `state.json` also sets `stage` from the table below. A missing `stage` is not a mismatch. A `stage` that differs from the computed one is reported as `recorded <x>, files say <y>`.

A directory under `.agents/work/` is a work item only when it holds `plan.md` or `state.json`. The verdict of a verify report is its first line that starts with `Verdict:`, and a report without one gives no verdict. The first row that matches wins. The linked spec is the plan's `spec:`, and a spec that no plan names is read the same way. Its `status` is defined by the work-planning [spec contract](../../work-planning/references/spec-contract.md#frontmatter), a plan's by the [plan contract](../../work-planning/references/plan-contract.md).

| Stage | Condition | Who acts next | Next step |
| --- | --- | --- | --- |
| `DONE` | the work item is archived, or a plan-less item has an empty `active_tasks` | nobody | nothing |
| `PARKED` | the linked spec is `parked` | person | unpark it, or nothing |
| `SPEC` | the spec is `draft` | person | answer its questions and approve it, `/ac:spec <spec>` |
| `BLOCKED` | the plan is `blocked`, or the newest ledger event of a plan-less item is `task_blocked` | person | resolve the blocker, then `/ac:implement <plan>`; for a plan-less item, repeat its request |
| `PLAN` | the spec is `approved` and no plan names it | agent | `/ac:plan <spec>` |
| `BUILD` | the spec is `in_progress` and no plan names it | person | continue in the checkout that holds its plan, or restore that work item |
| `PLAN` | the plan is `draft` with open owner decisions | person | answer them |
| `PLAN` | the plan is `draft` with blocking review findings not yet applied, or its body does not yet carry an amendment of its spec, or its spec was approved again after the plan was last written | agent | `/ac:plan`, naming the plan and the amendments, or `/ac:plan <spec>` |
| `PLAN` | the plan is `draft` | person | approve the plan |
| `READY` | the plan is `approved` and its spec is not `shipped` | person | `/ac:implement <plan>` |
| `BUILD` | the plan is `in_progress`, or a plan-less item has a non-empty or missing `active_tasks` | agent | `/ac:implement <plan>`; for a plan-less item, repeat its request |
| `FIX` | the plan is `completed`, the newest verify report says `NOT_READY`, and no `task_completed` or `run_completed` event is later than that report | agent | the route that `/ac:verify` gives for that gap; when a repair by `/ac:fix` or `/ac:pr-feedback` is already in, `/ac:verify <plan>` |
| `VERIFY` | the plan is `completed`, and the newest verify report is not `READY`, is missing, or is older than the last `task_completed` event | agent | `/ac:verify <plan>` |
| `SHIP` | the plan is `completed`, or it is `approved` and its spec is `shipped`, and no row above matches | person | see [Next step of `SHIP`](#next-step-of-ship) |

A spec with `status: shipped` that no plan names has no stage and is not listed. `SHIP` asks no network: it means "not merged, or not checked". A newest code review with `request-changes` that is later than every verify report and `task_completed` event of the item replaces the next step of `VERIFY` and `SHIP` with the route that `/ac:review` gives for its findings.

`/ac:fix` records in its own work item, so the plan's files do not show its repair. Where a step repeats after a repair, `/ac:verify <plan>` is what moves the stage on.

Three warnings stand beside the stage, not in place of it:

- `evidence older than the code`: the newest verify report is older than the newest commit that touches a file of the project root outside `specs/` and `.agents/` (`git log -1 --format=%cI -- . ':(exclude)specs' ':(exclude).agents'`, from that root).
- `uncommitted changes`: a tracked file has uncommitted changes.
- `spec shipped, plan <status>`: the linked spec is `shipped` and the plan is not `completed`.

### Next step of `SHIP`

The first line that matches:

1. The plan is `approved`: confirm that the change is delivered, then have the plan status corrected to `completed`.
2. Uncommitted changes belong to the work: commit them on request.
3. The plan is spec-linked, its `branch` is the current branch, its change has not merged, and it has no current [verification summary](../../work-planning/references/spec-contract.md#verification-summary): `/ac:verify <plan>`.
4. The item's `branch` is the base branch: push on request; when nothing is left to push, archive the item by hand on request.
5. Otherwise: `/ac:pr` on the item's branch, or merge its open PR.

## Naming a plan

A command that takes a plan writes the argument `<plan>`.

- `<plan>` is a slug with `.agents/work/<slug>/plan.md`, or a path to such a file.
- A slug or a path that resolves to `.agents/archive/*/<slug>/plan.md` names an archived plan. It is never picked, and each command keeps its rule for it: `/ac:implement` rejects it as `completed`; `/ac:verify` and `/ac:plan-review` record into a new plan-less item.
- For `/ac:implement` and `/ac:plan-review`, a one-word argument that names no plan is an error that lists the plans of the current branch; it is never taken as a direct request or a pasted plan. For `/ac:verify` the order is: a plan, then a [`<spec>`](../../work-planning/references/spec-contract.md#naming-a-spec), then an existing path as a free scope, and a spec lookup that finds no match goes on to the path test instead of ending in its own error; a one-word argument that is none of these is the same error, which also says that a one-word scope must be an existing path. An argument of several words, after a flag sentence is taken out of it ([Flags](#flags)), is a request, a scope, or a pasted plan.

When the command gets no argument, it picks the plan:

- The candidates are the work items whose `state.json` `branch` equals the current branch. An item without `state.json` or without `branch` is not a candidate, and the search writes nothing. On a detached HEAD there is no candidate.
- Each command applies its own eligibility rule to the candidates: `/ac:implement`, a plan that is `approved`, `in_progress`, or `blocked` with its blocker resolved; `/ac:verify`, a plan that is `completed` or `in_progress`; `/ac:plan-review`, a plan that is `draft` or `approved`.
- Exactly one eligible plan: the command uses it and says which, with its status.
- More than one: the command asks. `/ac:verify` adds the choice "no plan: verify the working state".
- None: `/ac:implement` asks for a plan or a scoped request; `/ac:verify` verifies the working state as plan-less work; `/ac:plan-review` asks for a plan.

A run that picked a plan is scoped to that plan, exactly as if the plan had been named. A bare `/ac:verify` therefore means "verify this branch"; a verification that must not use the plan gives a scope.

## Flags

A flag of an `/ac:*` command is a shortcut for one choice. These rules hold for every flag:

1. Every flag is optional. Without it, the command infers the choice from the argument and the request, and its output says what it chose. A command whose own text says that it always asks for a choice asks, in the form that its text gives.
2. When the command cannot infer a choice that changes the outcome, it asks one question through the question tool of the runtime (in Claude Code, `AskUserQuestion`), with the recommended option first. When the runtime cannot ask, as in a run without a user, the command takes the default that its own text names and says so.
3. A sentence in the argument that states the meaning of a flag, in any language, has the effect of the flag. A sentence here is two or more words, such as "only the plan", "sadece planla", or "derin incele". The command takes it out of the argument before it reads the rest, so what is left names the plan, the spec, the target, or the request as before, and nothing left means no argument. A bare word is never read as a flag: one word alone, such as `deep`, keeps its meaning as a plan, a target, or a request.
4. A `--name` that is addressed to the command and is not in its Usage block is an error: the command lists its flags, edits nothing, and writes no run state. A `--name` inside the described issue, request, or target is text, not a flag. When the session cannot tell which of the two a `--name` is, it asks before it does anything, and in a run that cannot ask it treats the `--name` as an error.

## `notepad.md`

Append-only; never rewrite earlier entries. Each entry is headed `## <ISO-8601> Task <id>` and filed under one of: Learnings (conventions, patterns), Decisions (choices made during execution), Issues (gotchas and workarounds), Problems (unresolved blockers). Read it once before each batch and pass the relevant entries to workers as inherited context.

## `ledger.jsonl`

One JSON object per line, appended as events happen:

```text
{"at": "<ISO-8601>", "event": "check", "task": "3", "check": "unit tests", "status": "PASS", "command": "<exact command>", "observable": "<what proved it>", "artifact": "evidence/<file>"}
```

Events: `run_started`, `run_resumed`, `run_reopened`, `task_started`, `check`, `task_completed`, `task_blocked`, `plan_review`, `code_review`, `final_verification`, `run_completed`. Ledgers written before this split use `review` for a plan review; read it as `plan_review`. Statuses follow the evidence contract. A task is `completed` in the plan only after its `task_completed` event cites passing checks, except a task struck through by an amendment, whose event cites the spec's Deviations entry instead (work-planning plan contract); under a commit strategy that event also carries `commit` (hash) and `message`, except for a struck-through task.

## Evidence records

Capture real output — command logs, HTTP responses, screenshots, data readbacks — under `evidence/`. Records that summarize a verification or a code review go under `reports/` and cite the raw files in `evidence/`. A `/ac:verify` run that is scoped to a plan, named or picked, also writes or removes the committed [verification summary](../../work-planning/references/spec-contract.md#verification-summary), only under the conditions of that section; the summary holds pointers and no raw output. A verification writes `reports/<stamp>-verify.md`, which opens with the line `Verdict: <READY | NOT_READY | INCONCLUSIVE>` and has one section per gate or criterion:

- **Tested** — the exact command or action and the surface it drove.
- **Observed** — the actual observable and the artifact path holding the raw output.
- **Why enough** — how this covers the intended behavior and what regression risk remains.
- **Omitted** — anything redacted or summarized.

A `WAIVED` check gets its own section naming the criterion, the check, the owner, the date, the reason, and its ledger event.

A code review writes `reports/<stamp>-code-review.md`: the target and reviewed revision, the verdict, areas reviewed, findings in the report format, and evidence gaps.

Never store secrets: redact tokens, credentials, auth headers, private keys, and secret-bearing environment dumps before writing, and summarize instead of copying when redaction is not reliable. An evidence record describes checks that ran; it never stands in for one that did not.

## Archive

Finished work moves from `.agents/work/<id>/` to `.agents/archive/<YYYY>/<id>/`, where `<YYYY>` is the UTC year of the move.

- Only finished items are archived: a planned item whose plan is `completed`, or a plan-less item whose `state.json` `active_tasks` is empty. A `draft`, `approved`, `in_progress`, or `blocked` plan is never archived.
- The automatic sweep also requires that the item's work PR is merged. It never archives an item whose PR is open or closed without merge, or that has no `branch` or no PR; those are archived only by hand, on user request.
- [`/ac:pr`](../../../commands/ac/pr.md) owns the sweep and runs it at its start. For each distinct `branch` among finished items it runs one standalone call, `gh pr list --head '<branch>' --author '@me' --state merged --json number,mergedAt`. An item is archived only if a returned PR has `mergedAt` later than the item's `updated_at`, compared as UTC instants; this guards against a reused branch name. The session running `/ac:implement` refreshes `updated_at` at the end of the run. `--author '@me'` guards against another author's PR with the same head branch name; such an item is archived by hand.
- Use a `branch` value only if it matches `^[A-Za-z0-9._/-]+$`, and pass it single-quoted. Otherwise skip the item and report it as `unsafe branch name`.
- The orchestrating agent performs the move. Skip and report it when `git check-ignore -q` fails on `.agents/archive/<YYYY>/<id>/evidence/x` or on `.agents/archive/<YYYY>/<id>/reports/x` (reason `evidence not ignored`), or when `.agents/archive/<YYYY>/<id>/` already exists. Otherwise move the item with a plain `mv`; when `.agents/work/` or `.agents/archive/` is tracked, report the move as an uncommitted change for the user to commit. Never merge into or overwrite an archive.
- Archived items are never edited. A later plan review, verification, or code review of archived work starts a new plan-less item, whose `plan` points at the archived plan.
- Known gap: merged work stays in `.agents/work/` until the next `/ac:pr` run or a manual archive. An item with any state write after its PR merged (for example a later `/ac:verify`) is skipped by every later sweep and is archived by hand.

## Migrating from the legacy layout

The catalog never uses the layout that kept plans in `.agents/plans/` and run state in `.agents/state/`; only the legacy check below looks into it, to list what it finds, and it never migrates on its own.

**Legacy check.** Every command or agent that discovers plans, or reads or creates run state, runs this first. If `.agents/plans/` or `.agents/state/` exists, read only the names and `status:` lines of the legacy items, and stop before any other read or write of plans or run state. Name each legacy item found, flagging every plan whose `status:` is `in_progress` or `blocked`, and point the user to these steps. In a spec-driven project, the check also runs the work-planning spec contract's [legacy spec layout check](../../work-planning/references/spec-contract.md#legacy-spec-layout), which names the legacy spec items and stops in the same way.

**Migration steps.** Perform them only when the user asks; there is no script.

1. Move `.agents/plans/<slug>.md` to `.agents/work/<slug>/plan.md`.
2. Move `.agents/plans/<slug>.explain.html` to `.agents/work/<slug>/plan.explain.html`.
3. Move `.agents/state/<id>/*` to `.agents/work/<id>/` (planned and plan-less ids alike).
4. Rewrite `state.json` `plan` and any spec frontmatter `plan:` that points at the old path to the new `.agents/work/<slug>/plan.md`.
5. Move report files and ledger lines as they are; never rewrite them. Legacy `review` ledger events keep being read as `plan_review`.
6. A finished legacy item (plan `completed`, or plan-less with empty `active_tasks`; a migrated plan-less item without `active_tasks` counts as finished only after the user says so, and the migrating session then sets `active_tasks: []`) may go straight to `.agents/archive/<YYYY>/<id>/` under the Archive move rules, without the merge condition.
7. Files in `.agents/plans/` without `status:` frontmatter are not ac plans (for example Claude Code native plan-mode files from the old `plansDirectory` setting). List them; the user decides whether to delete or move them.
8. Remove the empty legacy directories. The check keeps stopping until both are gone.
