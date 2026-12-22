---
name: ac:implement
description: "Run an approved plan, or a clear scoped request, end to end in the main session with per-task verification."
argument-hint: "[plan | scoped request]"
---

# `/ac:implement` — Execute a Plan or Scoped Request

Carries an approved plan through to completion with per-task verification. The plan is the contract; execution does not redesign it. A request that is already clear runs the same way without a plan file.

## Usage

```
/ac:implement [plan]             # omit to pick the current branch's plan when exactly one is eligible
/ac:implement <scoped request>   # implement an already-clear change without a plan file
```

## Workflow

Activate `plan-execution` and run the plan or request yourself, in this session: dependent tasks build on each other's output, so they keep one context and no handoff. Dispatch a `worker` only for a batch of two or more ready tasks with disjoint declared write sets, or for one large mechanical task whose output would flood this context. Do not route the run to `executor`.

Run the [legacy check](../../skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout) before any plan or run-state access.

### 1. Select and gate the input

After the legacy check passes, the run-state reference's [Naming a plan](../../skills/plan-execution/references/run-state.md#naming-a-plan) decides whether the argument names a plan, and which plan is picked when there is no argument. An archived plan is rejected as `completed`, and the run writes nothing; it is never a direct request. A one-word argument that names no plan is an error that lists the plans of the current branch, and an argument of several words that names no plan is a direct request.

**Plan.** Start only from `status: approved`; resume `in_progress`, or `blocked` after its blocker is resolved. A resumed plan also takes the Convergence tasks that the plan contract gives it for a verify gap that no unfinished task covers, or for a code review or PR finding that the user routed to it. Reject draft, ambiguous, or still-blocked plans. A `completed` plan is accepted in two cases only:

- **Reopen.** It is not archived, its work item has not [merged](../../skills/work-planning/references/spec-contract.md#frontmatter), and `/ac:verify` recorded a `missing` or `partial` gap, the user routed a `contradicts` gap or a code review or PR finding to it, or the user amends its linked spec. Reopen it per the [plan contract](../../skills/work-planning/references/plan-contract.md), and its linked spec per the spec contract.
- **Ship only.** It is spec-linked, it is not archived, and its ship step has not run. Run only the ship step.

Every other `completed` plan is rejected; a merged one gets the after-merge route: `/ac:spec` for new behavior, `/ac:fix` for a defect.

**Direct request.** Accept it only when the target files or area, the expected behavior, and the acceptance conditions are already known or settled by the repository. State those three before the first edit; they are the contract in place of a plan. Send broken behavior to `/ac:fix`, and anything ambiguous, multi-step with open decisions, or crossing a risk boundary to `/ac:plan` instead of guessing. In a spec-driven project (its root holds `specs/changes/`), for work that no unmerged spec-linked change owns, first run the work-planning spec contract's [lane triage](../../skills/work-planning/references/spec-contract.md#lane-triage): `BUG` goes to `/ac:fix`, `CHANGE` goes to `/ac:spec`, and only `TRIVIAL` runs here.

If the plan carries `spec:`, read that spec (a moved path resolves per the spec contract) and move it `approved → in_progress` when execution starts or resumes; refuse the plan when the spec is `parked`. When execution starts, also set every ADR the plan cites from `proposed` to `accepted`. The spec's requirements, success criteria, scenarios, and preserved behavior are part of the contract alongside the plan's tasks.

These start checks run on `approved → in_progress`, before any status write to the plan, its spec, or its ADRs, and never on resume or reopen:

1. The plan or its linked spec lacks `approved_by` or `approved_at`: ask the user to confirm the approval, then write the fields.
2. A `plan_review` receipt exists and the [plan body digest](../../skills/plan-execution/references/run-state.md#plan-body-digest) differs from the latest one: say so and ask whether to continue; when the user says no, the plan stays `approved` and the run does not start.
3. A linked spec has unchecked items in `checklists/*.md` (`[x] omitted (small)` counts as checked): list them and ask whether to continue. Record a `check` event, `PASS` when the user continues and `BLOCKED` when the user stops; on `BLOCKED` the plan stays `approved` and the run does not start.

### 2. Execute task by task

Create or resume the run state in `.agents/work/<id>/` before the first dispatch; a resumed run continues from its recorded state and never replays completed tasks. Turn the plan's tasks into a dependency graph. A task is `in_progress` only while it is genuinely executing; parallelize independent tasks only when their write surfaces do not conflict. Delegate only to `worker`, `explorer`, `researcher`, and `advisor`, following the acyclic graph — never `planner` or `executor`.

Each delegation carries the task goal verbatim, allowed files, inherited decisions, acceptance criteria, required evidence, and exclusions.

### 3. Verify each result

Inspect every changed file and verify the evidence before marking a task `completed` — a worker's summary is not proof. Record checks as `PASS`, `FAIL`, `BLOCKED`, `NOT_APPLICABLE`, or `WAIVED` (per the [evidence contract](../../skills/plan-execution/references/evidence-contract.md)) with command, scope, and observable, as ledger events with captured output under the run's `evidence/`. Security, auth, sensitive data, schema or migrations, shared APIs, CI, and critical user-facing changes require an independent `advisor` review of the task's diff, read-only and in a fresh context, before the task is `completed`.

### 4. Finish or stop honestly

Run the plan's final verification pass against the delivered state. If the plan is wrong or a required decision is unresolved, report the blocker — do not substitute a design. Update task states in the plan file as they change. When this session implemented any task, report the run as `completed — self-verified`: the independent readiness gate is then `/ac:verify`, required before `/ac:pr`.

When implementation cannot follow a linked spec as written, do not change the requirement silently: ask the user to keep the requirement, amend it, or descope it, then append one entry with the deviation, its reason, and that decision to the spec's `## Deviations` section, and continue only with that decision. An amendment follows the spec contract's [Amending after approval](../../skills/work-planning/references/spec-contract.md#amending-after-approval) section, which gives the entry its form, and so does an amendment the user asks for during the run; dropping or moving a requirement follows its Descoping rule. When a decision of the linked change's `design.md` changes during the run, follow the [design artifacts](../../skills/work-planning/references/design-artifacts.md#designmd) rule: its `DD-<n>` keeps its ID and gets the new text, the reason goes under the spec's Deviations, and a change that affects a requirement is asked about first. The last item of final verification is the spec contract's ship step: move the spec to `shipped`, merge its deltas, and its `data-model.md` and `contracts/` when it has a `design.md`, into the living spec folder `specs/living/<capability>/`, and move the change directory under `specs/changes/archive/`, in the working tree of the plan's last PR. A re-ship after a reopen is idempotent, and the ship step stops on a target change that is not shipped (spec contract [Requirement IDs](../../skills/work-planning/references/spec-contract.md#requirement-ids)). Record it as a `check` ledger event; the plan is not `completed` until it passes. When the merge would push the living spec past its size limit, stop and propose the split; a living spec already past it follows the contract's Living spec size rule and does not stop the ship. Before marking the plan `completed`, confirm that ADRs the plan cites are `accepted` and that a structure change updated `docs/ARCHITECTURE.md` when that file exists.

## Output

The plan that the run used, with its status and `picked` when no argument named it; per-task status with evidence and commit hashes when committed, the final verification verdict, the run-state path, and any blockers or follow-ups.

## Next Step

Close the turn by mapping the execution outcome to one command:

- All tasks complete, evidence green → `/ac:verify` for the independent readiness gate; for a spec-linked plan, `/ac:verify <plan>`, which stays scoped to that plan when the branch has more than one
- A gate failed or a defect surfaced → `/ac:fix <symptom>`
- The change crosses a risk boundary and needs an independent pass → `/ac:review`
- Blocked on a plan defect or owner-decision → state the blocker and stop

After a clean verify, the delivery path is `/ac:pr`; with `commits: none`, commit first through the `git-workflow` skill's COMMIT mode on request. A spec-linked plan with uncommitted changes takes another order, because the [verification summary](../../skills/work-planning/references/spec-contract.md#verification-summary) is written only for a committed state: commit on request first, then `/ac:verify <plan>`, then commit the summary on request, then `/ac:pr`. Never push or open a PR without explicit authorization.

Under the recommendation, add a `/goal` line as the [next-step reference](../../skills/plan-execution/references/next-step.md) defines, matching the outcome's recommendation, for example:

- `/ac:verify` → `/goal /ac:verify reports READY for <plan>`
- `/ac:fix` → `/goal <symptom> no longer reproduces and /ac:verify reports READY`
- `/ac:review` → `/goal /ac:review reports approve or approve-with-nits for <plan>`

For a spec-linked plan with uncommitted changes, set the `/ac:verify` goal after the user commits.

## Boundaries

- Do not start from a draft plan or silently redesign an approved one.
- Do not run a direct request whose scope or acceptance conditions are unclear; route it to `/ac:plan`.
- Do not rewrite a spec's requirements to match the code on your own: ask, then record the deviation with the user's decision. Only an amendment changes the text.
- Commit only as the approved plan's `commits` strategy allows; a direct request without a plan never commits. Do not push, create branches, open a PR, merge, deploy, or alter shared state without explicit authorization.
