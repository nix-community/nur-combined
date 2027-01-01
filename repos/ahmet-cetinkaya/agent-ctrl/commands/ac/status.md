---
name: ac:status
description: "Report where the current work stands: stage, who acts next, and the next step. Reads only."
argument-hint: "[plan]"
---

# `/ac:status` — Where the Work Stands

Answers one question from the files, without reading the plan, ledger, and reports by hand: what stage is the work in, who acts next, and with which command.

## Usage

```
/ac:status            # the current branch's work in detail, other open work as one line each
/ac:status <plan>     # one work item in detail
```

The [flags rule](../../skills/plan-execution/references/run-state.md#flags) applies; this command has no flag.

## Workflow

Run the [legacy check](../../skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout) before any plan or run-state access. Read only what the [stage table](../../skills/plan-execution/references/run-state.md#stage) needs, and stay in this session.

1. **Select.** With `<plan>`, named as [Naming a plan](../../skills/plan-execution/references/run-state.md#naming-a-plan) says, report that item. `<plan>` may also be the id of a plan-less item. An archived plan is reported as `DONE`. A one-word argument that names no item is an error that lists the items of the current branch. Without an argument, the items in detail are those whose `state.json` `branch` equals the current branch; report all of them and ask nothing. Order them by `updated_at`, newest first, with the `DONE` ones last and as one line each. Every other unarchived item with `plan.md`, or without it and with a non-empty or missing `active_tasks`, and every spec under `specs/changes/active/` or `specs/changes/parked/` that no plan names, is one line.
2. **Compute.** Apply the stage table to each selected item, and its warnings to each item in detail. Compare the result with the recorded `stage`.
3. **Report.** Never repair a mismatch, a stale report, or a missing file: name it.

## Output

For each item in detail:

```text
<id> — <STAGE>
Next: <who> — <command or action>
Plan: <status, or none> · Spec: <status, or none> · Tasks: <completed>/<total>   # the task states of the plan
Last verify: <verdict and date, or none>
Blocked by: <blocker>                      # only when blocked
Open: <owner decisions of the plan, or [NEEDS CLARIFICATION] markers of the spec>   # only when any
Note: <mismatch | warning | code review after the last task, with its verdict>      # only when any
```

Then, without an argument, one line per other item: `<id> — <STAGE> — <who>: <next step>`, with `(spec shipped, plan <status>)` added when that warning applies, because the next step of such an item is stale. When the current branch has no item, say so first. When there is no open work at all, say only that.

## Next Step

Close the turn with the next step of the first item in detail that is neither `DONE` nor `PARKED`, taken from the stage table, under the [next-step reference](../../skills/plan-execution/references/next-step.md). When there is no such item, recommend nothing and add no `/goal` line. Add a `/goal` line that matches the recommendation, for example:

- `BUILD` → `/goal every task in <plan> is done and /ac:verify reports READY`
- `VERIFY` → `/goal /ac:verify reports READY for <plan>`
- `SPEC` → `/goal <spec> has no open [NEEDS CLARIFICATION] marker and its requirements checklist passes`

## Boundaries

- Read only: no file write, no `state.json` update, no commit, no network call, no `gh`.
- Report the stage and nothing beyond it: no percentage, no time estimate, no other repository or worktree.
- A summary of a report is not proof; quote its verdict and date, and leave readiness to `/ac:verify`.
