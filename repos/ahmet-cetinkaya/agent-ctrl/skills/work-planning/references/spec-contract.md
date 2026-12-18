# Spec Contract

A spec records **what** the system must do and **why**, never how. It is the upstream artifact of a plan: `/ac:spec` writes it, the user approves it, and `/ac:plan` derives tasks from it. Technology, file layout, and implementation choices belong in the plan.

## Layout

```
specs/<capability>/SPEC.md              # living spec: current truth for one capability
specs/changes/<NNNN>-<slug>/SPEC.md     # change spec: one new feature or one delta
specs/changes/<NNNN>-<slug>/checklists/ # requirements.md quality record and optional domain checklists
specs/changes/<NNNN>-<slug>/{research.md,data-model.md,contracts/}  # design, written by /ac:plan when needed
specs/changes/archive/<NNNN>-<slug>/    # shipped changes, immutable once merged
specs/changes/archive/<NNNN>-<slug>/verification.md  # verification summary, written by a plan-scoped /ac:verify on READY
specs/changes/parked/<NNNN>-<slug>/     # parked changes, not in flight
```

All spec artifacts live under `specs/` at the project root; only work items live under `.agents/work/`.

- `<capability>` is a short kebab-case domain name (`auth`, `billing`, `export`). `changes` is reserved and cannot be a capability name. A brand-new capability is created by the first change that ships to it.
- `<NNNN>` is a four-digit sequence: the highest number found under `specs/changes/` (including `archive/` and `parked/`) plus one. Never reuse a number. When `/ac:pr` finds the number already taken on the base branch, the change takes the next free number before its first merge, the one time a number changes: rename the directory and rewrite every reference to the old number (the plan's `spec:`, qualified IDs in the living spec and in other change specs, the Traceability table, and the History line).
- Spec directories stay outside `.agents/work/`; the plan-execution run-state reference's [Naming a plan](../../plan-execution/references/run-state.md#naming-a-plan) says how a command finds a plan under `.agents/work/*/plan.md`.
- The design files beside a spec are the plan's, not the spec's; [design artifacts](design-artifacts.md) defines when each is written.

### Naming a spec

A command that takes a spec writes the argument `<spec>`. `<spec>` is a path to a `SPEC.md` or to its directory, a change number (`2` or `0002`), or `<NNNN>-<slug>`. A number or a name is searched under `specs/changes/`, `specs/changes/archive/`, and `specs/changes/parked/` together. One match: the command uses it and prints the resolved path of its `SPEC.md`. More than one: an error that lists the matches. None: an error, except in `/ac:verify`, whose order goes on to a path as [Naming a plan](../../plan-execution/references/run-state.md#naming-a-plan) says. A living spec under `specs/<capability>/` is named by its path only.

## Frontmatter

```yaml
---
status: draft
shape: full # full | small; see Small change spec
capability: <capability>
supersedes: # optional: <NNNN>/FR-### entries this change replaces
approved_by: # written on approval
approved_at: # written on approval: <YYYY-MM-DD>
parked: # only while parked: <YYYY-MM-DD> — <reason>
---
```

A missing `shape:` means `full`, so existing specs need no change.

A recorded `specs/changes/<NNNN>-<slug>/` path that no longer exists resolves to `specs/changes/archive/<NNNN>-<slug>/` or `specs/changes/parked/<NNNN>-<slug>/`; the ship, park, and unpark moves never rewrite a recorded path. A spec does not record its plan: its **linked plan** is the plan whose `spec:` names this change. A `plan:` field left in an older spec is ignored.

Lifecycle values are `draft`, `approved`, `in_progress`, `shipped`, and `parked`. `status` holds exactly one of these values; a note such as "post-MVP" goes in the body, never in the field.

- `/ac:spec` writes and revises `draft`.
- Only explicit user approval changes `draft → approved`. On that message the main session, never a subagent, writes `status: approved`, `approved_at`, and `approved_by`: the approver the message names (for example "god for the owner"), otherwise the repository's `git config user.name`. An approved spec without these fields is confirmed with the user before it is planned or run, and the fields are then written; existing specs are not migrated. Approval covers the intent, not the risky operations a later plan may propose.
- After approval, the text of an entry changes only by an [amendment](#amending-after-approval), and an entry leaves only by [Descoping](#descoping); the spec is not returned to `draft` for either.
- The session running `/ac:implement` changes `approved → in_progress` when the linked plan starts or resumes, and `in_progress → shipped` only in the ship step, after the rest of the plan's final verification passes.
- A `shipped` change is merged into its living spec and moved under `archive/` by the [ship step](#ship-step). A change is **merged** when the PR that delivers it to the final target has merged: the work item's PR, or under phased delivery the final umbrella PR, whose head is the umbrella branch the work item records. Find it with `gh pr list --head '<branch>' --base '<target>' --author '@me' --state merged --json number,mergedAt`, where `<target>` is the final target (the repository's default branch unless the plan names another), both names checked and quoted as in the archive sweep. Count only a PR whose `mergedAt` is later than the work item's `started_at`, because an earlier PR from a reused branch name predates this work; the archive sweep compares `updated_at` instead, because it also requires that nothing was written after the merge. An empty result means not merged; ask the user only when `gh` is unavailable or the work item has no `branch`, except in a `/ac:verify` run, which does not ask (Verification summary, condition 4).
- Until it has merged, a shipped change can be **reopened**: when `/ac:verify` records a `missing` or `partial` gap, the user routes a `contradicts` gap or a code review or PR finding to its plan, or the user amends it, the session running `/ac:implement` sets `shipped → in_progress` and moves the directory back to `specs/changes/<NNNN>-<slug>/`; the plan reopens per the [plan contract](plan-contract.md), and both reopen only within the plan contract's Convergence limit. The reopen also removes the verification summary of the change (see [Verification summary](#verification-summary)). If that directory already exists, the session resumes it and never overwrites it. A reopen is refused while another shipped change on the same branch modifies this change's IDs.
- Archived specs are immutable once merged: new behavior is a new change (`/ac:spec`), and a defect goes to `/ac:fix`.
- Only the user's decision parks a change: set `status: parked`, fill `parked:`, and move the directory to `specs/changes/parked/`. A parked change is never planned or run: parking it sets every linked plan that is `in_progress` to `blocked`, with the park as the blocker; a linked plan that has not started keeps its status and does not start while the spec is parked. Unparking is also the user's decision: move the directory back, clear `parked:`, and set `draft`, so the user approves it again. A linked plan that is `approved` and has not started then returns to `draft` with its approval fields cleared, as for an amendment. A `blocked` plan resumes only after the user approves the spec again, and what changed in the spec since the park reaches that plan as an [amendment](#amending-after-approval).

## Change spec body

A `shape: full` spec has every section below. A `shape: small` spec has fewer; see [Small change spec](#small-change-spec).

1. **Intent** — the outcome and the reason, in the user's language, three to five sentences.
2. **User stories** — `### US<n> — <title> (Priority: P<n>)`. Each story says why it has that priority, names its independent test (how it could be demonstrated alone), and lists its Given/When/Then scenarios, numbered `S1`, `S2` inside the story. P1 is the smallest slice that delivers value on its own.
3. **Requirements** — `FR-###` in EARS form (see below). Every requirement must be testable, technology-agnostic, and traceable to a story.
4. **User experience** — always present. Either the single line `none — no user interface`, or: the flow, every visible state (success, empty, loading, error, unauthorized), a link to a fixed version of the design when one exists, and the accessibility expectations. Every listed state is covered by a scenario or an `FR-###`. Never invent visuals; a design link that points at a version still changing is not fixed. A design change after approval is a spec change, not a silent update.
5. **Key entities** — only when the change involves data: each entity, what it represents, its key attributes, identity, and relationships, without storage or schema detail.
6. **Success criteria** — `SC-###`: measurable outcomes an observer can confirm without reading the code.
7. **Edge cases** — empty, invalid, boundary, concurrent, unauthorized, and failure inputs, each with the required behavior.
8. **Assumptions** — defaults adopted instead of asking, so the user can correct them.
9. **Out of scope** — what this change deliberately does not do, plus the record of a declined split (see Size).
10. **Clarifications** — `### Session <YYYY-MM-DD>` with `- Q: … → A: …` lines, appended by later `/ac:spec` runs, and one `- Deferred: <area> — <reason>` line for each high-impact area a refinement left open. A later answer replaces the line; after approval the answer arrives as an [amendment](#amending-after-approval) when it changes an entry, and otherwise as a Decision in the plan.
11. **Deviations** — appended by the main session when implementation cannot follow the spec as written, or when the user amends or descopes an entry: what deviated or changed, why, and the user's decision. Empty until the first such decision.

When the change alters an existing capability, section 3 is split into delta blocks that reference the living spec:

- `### ADDED` — new requirements.
- `### MODIFIED` — the complete revised text of an existing requirement, keeping its [qualified ID](#requirement-ids).
- `### REMOVED` — the qualified ID and a one-line reason.
- `### PRESERVED` — `PB-<n>` statements naming behavior that must keep working after the change. At least two; they become regression criteria.

When the behavior being changed has no living-spec entry yet, the new behavior goes under `ADDED`, and the `PRESERVED` statements are taken from the current code or a run of it, never from assumption. `MODIFIED` and `REMOVED` always cite an existing qualified ID.

## Size

One change spec covers one user capability that fits in a single plan. When the intent spans more than one capability, or the spec needs more than ten `FR-###` entries, recommend a split: name each resulting change spec and the order to ship them. When the user keeps it whole, record that under Out of scope as `Split: proposed <spec names>; kept as one — <reason>`.

## Small change spec

A change may use `shape: small` when it has one user story, at most three `FR-###` entries, no Key entities, and no new user-interface state; the form for a change with no observable behavior change, below, is the exception to both rules about the user story and Success criteria. Its body keeps only Intent (one to three sentences), Requirements (with the delta blocks and at least two `PRESERVED` statements when it alters a capability), Success criteria, the Edge cases that apply, and Out of scope; Assumptions, Clarifications, and Deviations appear only when they have entries. Each `FR-###` traces to the Intent instead of a user story. A small spec that grows past these limits becomes `shape: full` before approval.

A change with no observable behavior change (a refactor, or a shared-code edit that the [lane triage](#lane-triage) sent here) uses the small shape in this form:

- Requirements holds the single line `none — no observable behavior change`, followed by `### PRESERVED` with at least two statements.
- It needs no user story and no user flow.
- It has no Success criteria section: its `PB-<n>` statements are its criteria, and the requirements checklist marks the Success criteria item `[x] omitted (small)`.
- Its `capability:` is the capability whose behavior the `PRESERVED` statements pin.
- Its ship step merges no entry and adds only the History line; when the capability has no living spec yet, the ship step creates one that holds that line.

## Descoping

After approval, a requirement, success criterion, scenario, or preserved behavior is never deleted. Descope it only with the user's decision: strike the entry through and append where it went, then record the decision under Deviations.

```markdown
- ~~**FR-004**: WHEN … THE SYSTEM SHALL …~~ → moved to `0012-bulk-export`
- ~~**SC-002**: …~~ → dropped: <reason>
```

A struck-through entry keeps its row in traceability and evidence tables, which cite the move instead of evidence. A security, privacy, or authorization entry cannot be dropped, only moved to another change spec.

## Amending after approval

After approval, and until the change has [merged](#frontmatter), the text of a requirement, success criterion, scenario, or preserved behavior changes only by an **amendment**: the user's explicit decision, applied by the main session, never a subagent. Removing an entry stays [Descoping](#descoping).

The spec's status decides where the amendment runs:

- `approved`, linked plan not started: the main session that the user is in.
- `in_progress`, or `approved` again after an unpark while its plan has started: the session running `/ac:implement <plan>`.
- `shipped`: the session running `/ac:implement <plan>` reopens the change first, as the lifecycle says, and then amends it. `/ac:spec` never edits a spec under `archive/`.

That session applies the amendment in this order:

1. Ask, showing the proposed text and the plan delta that the [plan contract](plan-contract.md) defines, with the new Commit strategy rows when the plan has a commit strategy.
2. On the decision, append `- <YYYY-MM-DD> — <ID>: <old text> → amended: <reason>. Decided by <name>.` under `## Deviations`, with the name chosen as `approved_by` is.
3. Replace the entry text in place and keep its ID. A new entry takes the next unused ID in its series.
4. Re-evaluate the items of `checklists/requirements.md` that the change touches.
5. Apply the plan delta.

The amended text carries no open `[NEEDS CLARIFICATION]` marker. The spec keeps its status, `approved_by`, and `approved_at`. An amendment that adds a user story, changes the capability, or breaks the [Size](#size) rule or the small shape's limits is refused: that is a new change spec. Every deviation that `/ac:implement` raises ends in one of three decisions: keep the requirement, amend it, or descope it.

## Requirement format

Use EARS patterns with `SHALL`:

| Pattern           | Form                                                     |
| ----------------- | -------------------------------------------------------- |
| Ubiquitous        | `THE SYSTEM SHALL <behavior>`                            |
| Event-driven      | `WHEN <trigger> THE SYSTEM SHALL <behavior>`             |
| State-driven      | `WHILE <state> THE SYSTEM SHALL <behavior>`              |
| Unwanted behavior | `IF <condition> THEN THE SYSTEM SHALL <behavior>`        |
| Optional feature  | `WHERE <feature is present> THE SYSTEM SHALL <behavior>` |

Scenarios under user stories are numbered inside their story (`S1`, `S2`) and use `Given <state>`, `When <action>`, `Then <observable>`. A requirement without an observable is not finished.

## Requirement IDs

Inside its own change spec, an entry uses its bare ID (`FR-004`, `SC-002`, `PB-1`). Everywhere else (the living spec, other change specs, `supersedes:`, and `MODIFIED` and `REMOVED` blocks) it is qualified with the number of the change that added it: `<NNNN>/FR-###`. A scenario is cited by its story and number, `US<n>/S<k>`, and as `<NNNN>/US<n>/S<k>` outside its own change; existing specs are not migrated, and an unnumbered scenario is cited by its position in its story. The linked plan's Traceability table and the verify criteria rows keep this change's own entries bare and qualify every other change's entries. A qualified ID is permanent; a modification or a split keeps it, and only a renumber before first merge (see Layout) changes it.

A change may modify or remove another change's entry only by its qualified ID. The target change counts as shipped when its directory is under `specs/changes/archive/` with `status: shipped` in the working tree. Until then, the dependent change's ship step stops, and its plan goes `blocked` with a blocker that names the target's qualified ID.

## Uncertainty

Make an informed default and record it under Assumptions rather than stalling. Mark only what a default cannot settle with `[NEEDS CLARIFICATION: <question>]`, at most three per spec, prioritized scope > security and privacy > user experience > technical. A spec with an open marker stays `draft`.

## Ship step

The ship step closes a change. It is the last item of the linked plan's final verification and runs at the end of each run that completes the plan; a re-ship is idempotent. Its changes go into the same PR as the plan's last task (with phased delivery, the final umbrella PR), never into a follow-up PR. Before step 1, check every modified or removed target (see [Requirement IDs](#requirement-ids)); when one is not shipped, stop without changing the spec, the living spec, or the change directory:

1. Set `status: shipped`.
2. Merge the change into its living spec (see Living spec merge), including the `## History` entry.
3. Move `specs/changes/<NNNN>-<slug>/` to `specs/changes/archive/<NNNN>-<slug>/`.

A change has **lifecycle drift** when any of these holds:

- its linked plan is `completed` or archived, but the ship step did not run;
- it has `status: shipped` outside `archive/`, or sits in `archive/` without `status: shipped` or without a History entry in its living spec;
- it has `status: parked` outside `parked/`, or sits in `parked/` without `status: parked`;
- its `status` is not exactly one lifecycle value.

A reopened `in_progress` change whose History entry exists only on its unmerged branch is not drift.

`/ac:implement` final verification, `/ac:verify`, and `/ac:pr` treat drift on the delivered change as a failing gate. Drift on any other change is reported, never fixed silently; repairing an existing project's specs is the user's decision.

## Verification summary

A verification summary is the committed record of how a shipped change was proven: `specs/changes/archive/<NNNN>-<slug>/verification.md`. Its rows are pointers; raw output stays under `.agents/work/<id>/evidence/`.

Only a `/ac:verify` run writes or removes the summary, and only a run scoped to the plan, in the step that writes its evidence record; the one other removal is a reopen by `/ac:implement`. The executor that runs the gate writes it itself, never through a `worker`. The readiness passes inside `/ac:fix` and `/ac:pr-feedback` never write or remove it. Every other project file stays read-only for a verification.

The run writes the summary when all of these hold:

1. The run is scoped to a plan whose `spec:` names the change: `/ac:verify <plan>`, or a `/ac:verify` without an argument that picked that plan as the run-state reference's [Naming a plan](../../plan-execution/references/run-state.md#naming-a-plan) says. A run that has no plan, that is given an archived plan, or that is scoped to a path or to a spec, writes and removes nothing.
2. The verdict is `READY`.
3. The change is `shipped`. Under phased delivery this is the final umbrella verification.
4. The change has not [merged](#frontmatter); the test uses the work item of the linked plan. When `gh` is unavailable or the test gives no answer, the run does not ask the user: it writes nothing, removes nothing, and gives the reason in its Output.
5. The working tree of the project root has no uncommitted change, so that the summary can name the commit it verified. The run checks this at its start with `git status --porcelain -- . ':(exclude).agents/work' ':(exclude).agents/archive'`, where an untracked file that is not ignored counts, and writes only when `HEAD` is still the same commit at its end.

When a condition does not hold for a spec-linked change, a `READY` run writes no summary and gives the reason in the Summary line of its Output. When only condition 1 fails and a work item on the current branch has a spec-linked plan, the reason names `/ac:verify <plan>` for that plan; this happens when the run was given a scope, or when the branch has more than one eligible plan and none was chosen.

The summary has this form:

```markdown
# Verification summary

- Verdict: READY
- Verified: <YYYY-MM-DD> by `/ac:verify`
- Revision: <full commit hash of HEAD>

## Criteria

| Criterion | What was checked | How | Result |
| --- | --- | --- | --- |
| FR-001 (<short title>) | <behavior exercised> | <test name or command> | PASS — <observable> |
| ~~SC-003~~ | — | — | descoped → <where it went> |

## Gates

| Gate | How | Result |
| --- | --- | --- |

## Waived

<criterion — check — owner, date, reason; or "none">
```

- One row per `FR-###`, `SC-###`, `US<n>/S<k>`, and `PB-<n>`, each with its short title; another change's entry carries its qualified ID.
- "How" is a test name or a command that a reader can run again, with paths relative to the project root.
- No cell of the file holds a secret, a credential, personal data from a readback, an absolute local path, or a path into `.agents/`. Summarize and redact an observable as the evidence record does; when a command cannot be written without a secret, describe the action.
- A descoped entry keeps its row and cites the move. A `WAIVED` check is listed under Waived.
- The title carries no change number, so a renumber of the directory needs no edit of the file.

The summary exists only while the latest plan-scoped verification of the change was `READY`:

- A run that meets the five conditions overwrites it.
- A run scoped to the plan (condition 1) that reports `NOT_READY` or `INCONCLUSIVE` for the same unmerged change removes it and says so in its Output. The removal is an uncommitted deletion: commit it before the next `/ac:verify <plan>`, or that run fails condition 5.
- A `READY` run that fails only condition 5 leaves an existing summary as it is; its Revision line then decides in `/ac:pr`.
- A reopen removes it together with the move of the directory.
- After the change has merged, it is immutable with its directory.

`/ac:pr` judges a summary by its Revision line:

- **Missing:** `verification.md` is not in the change's directory, or it has no line of the form `- Revision: <value>`.
- **Stale:** the Revision names no commit of this repository, the Revision commit is not an ancestor of `HEAD`, or a file outside `specs/` changed since that commit. From the project root, with each call standalone: `git merge-base --is-ancestor <revision> HEAD` must succeed, and `git diff --name-only <revision> HEAD -- . ':(exclude)specs'` must print nothing. A call that fails for any other reason also counts as stale.

The test has four limits. A clone that lacks the work item under `.agents/work/` does not run the Verification summary row of `/ac:pr` for that change. A change under `specs/` after the Revision commit is not detected. A later `NOT_READY` from a run that is not scoped to the plan, for example one that was given a path as its scope, leaves a current summary in place. A rebase, a squash, or an autosquash of fixup commits after the verified commit leaves the Revision commit outside the branch history: before the gate the summary is then stale, so squash fixups before `/ac:verify <plan>`; after the gate, `/ac:pr` does not rebase.

## Living spec merge

On ship, the session running `/ac:implement` applies the change to `specs/<capability>/SPEC.md`. The body is organized by topic headings a reader recognizes, never by change:

- ADDED entries go under their topic with their qualified ID.
- MODIFIED entries replace the prior text in place, keep the ID, and add `(modified by <NNNN>)`.
- REMOVED entries are deleted.
- Struck-through descoped entries are not carried over, and PRESERVED statements are dropped (they described the unchanged baseline).

The living spec keeps the same body sections minus Clarifications and Deviations; checklists and the verification summary stay with the archived change. `## History` is the only per-change list: one `<NNNN>-<slug> — <date>` line per change.

A re-ship after a reopen merges by qualified ID: it replaces this change's entries, adds the missing ones, deletes the entries this change added earlier but no longer has, restores the entries it no longer modifies or removes from `git show origin/<base>:specs/<capability>/SPEC.md` (`<base>` is the final target that **merged** names; run `git fetch origin <base>` first), and keeps the change's one History line with the new date.

### Living spec size

A living spec stays readable for one person: at most 400 lines and at most 30 requirements. A capability names one user-facing area a reader recognizes (`meeting-room`, `task-queue`), not the whole product; `/ac:spec` targets the narrowest existing capability and proposes a new one when none fits. When a merge would push a living spec past either limit, the session running `/ac:implement` stops before the merge and proposes a split: the new capabilities, the requirements each receives, and the History entries. The split runs only after the user approves it. Moved requirements keep their text and ID, and the old spec's History records each move as `split → specs/<capability>/SPEC.md`.

A living spec that is already past a limit does not block a ship: the merge goes ahead, and the first ship that touches it reports it as size drift with a split proposal; size drift is not lifecycle drift and fails no gate. The user's decision is recorded in that spec's History (`split → …`, or `Split: declined <YYYY-MM-DD> — <reason>`), and later ships follow it without asking again.

## Traceability

The plan derived from a spec carries a **Traceability** table: every `FR-###`, `SC-###`, `US<n>/S<k>`, and `PB-<n>` maps to at least one task and one evidence source. Verification reports every criterion with its evidence; a criterion without evidence blocks `READY`. A descoped entry cites its move instead (see Descoping).

## Lane triage

A project is **spec-driven** when its root holds `specs/changes/`. In a spec-driven project, a change to product code or behavior that no unmerged spec-linked change owns runs this triage before the first edit. In any other project the triage does not apply.

A spec-linked change that has not [merged](#frontmatter) owns the tasks of its plan and every verify gap, review finding, and PR finding on its diff. A change whose plan is under `.agents/archive/` owns nothing: its gaps and findings take the after-merge route. Owned work is never triaged. It keeps that change's existing routes: `/ac:fix` for a defect; step 4 of `/ac:pr-feedback` for a PR item that alters no criterion; a Convergence task through the reopen or resume route for a `missing` or `partial` gap or a finding the user routes to the plan; and an [amendment](#amending-after-approval) through `/ac:implement <plan>` when it alters a criterion.

Run the tests in this order and stop at the first one that holds:

1. **Deviation.** The current behavior deviates from what was agreed (a living-spec entry, an approved change spec, an accepted ADR, or a rule in the project instruction files), or a build, a test, or the program fails. The verdict is `BUG`.
2. **Behavior test.** The change alters a requirement, success criterion, scenario, or preserved behavior, or needs a new one. The verdict is `CHANGE`.
3. **Blast radius.** The change edits code that more than one caller uses: a component, helper, model, or contract. A caller search decides it. The verdict is `CHANGE`, even when the behavior test said no.
4. Otherwise the verdict is `TRIVIAL`.

Each verdict has its route:

- `BUG`: `/ac:fix` repairs it, with two exceptions: a repair too large for `/ac:fix` is planned with `/ac:plan`, without a spec, and an item raised in `/ac:pr-feedback` continues in step 4 of that command. The agreed entry is the acceptance criterion and is cited by its [qualified ID](#requirement-ids). A repair that would alter an agreed entry, or needs a new one, is `CHANGE`. Example: the living spec requires that an export includes archived items, and the export omits them.
- `CHANGE`: the invoked command stops, and the work starts at `/ac:spec <intent>`, with `--capability <name>` when a living spec covers the behavior. The spec uses `shape: small` when its limits hold. Example: a request that the export omits archived items, or the rename of a helper that six callers use.
- `TRIVIAL`: the invoked command continues and touches only what the request names. When the work then proves to alter a criterion or to reach shared code, the session stops and runs the triage again. Example: a typo in a label that one screen uses.

The session states the verdict and its evidence before the first edit: the entry, or the shared symbol and its callers. `BUG` and `TRIVIAL` then proceed. The user may overrule a verdict, and the command's report names the override.
