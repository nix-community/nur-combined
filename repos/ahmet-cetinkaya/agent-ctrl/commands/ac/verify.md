---
name: ac:verify
description: "Give a readiness verdict from evidence, with build, test, lint, type, and behavior checks."
argument-hint: "[plan | spec | scope]"
---

# `/ac:verify` — Verify Readiness

Answers one question with evidence: is the current state actually done and safe to hand off? Runs the project's real gates and reports observable results — a summary is not proof.

## Usage

```
/ac:verify                       # verify this branch: its plan when exactly one is eligible; ask when several are; the working state when none is
/ac:verify <plan | spec | scope> # verify a plan's outcome, a change, or a scope: an existing path, or a feature described in several words
```

## Order of Operations

Run the [legacy check](../../skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout) before any plan or run-state access. The run-state reference's [Naming a plan](../../skills/plan-execution/references/run-state.md#naming-a-plan) decides what the argument names and which plan is picked when there is none; a spec is named as the spec contract's [Naming a spec](../../skills/work-planning/references/spec-contract.md#naming-a-spec) says. A one-word argument that names no plan, no spec, and no existing path is an error: it lists the plans of the current branch, says that a one-word scope must be an existing path, and verifies nothing. Say which plan the run uses, or that it uses none.

1. **Reflection first** — validate the _task_ was actually accomplished. When a spec is linked (via the plan's `spec:` or the scope argument, a moved path resolving per the spec contract), reflection means a criterion ↔ evidence table: one row per `FR-###`, `SC-###`, `US<n>/S<k>`, and `PB-<n>` with the action or check that proves it. A checked task or a completion claim is not evidence: assess the current behavior. Classify every gap as `missing` (absent), `partial` (present but not satisfying the criterion), `contradicts` (conflicts with the spec or a project-instruction rule), or `unrequested` (behavior no requirement asks for). Without a linked spec, the classes apply in the same way to the acceptance criteria of the plan or of the request. A conflict with a project-instruction rule that the plan's Constitution Check records with its justification or the owner's decision is not a `contradicts` gap: the row cites that entry of the plan's Decisions. A criterion without evidence is an unmet requirement, except a struck-through descoped entry: its row cites its move and the decision under the spec's Deviations, and it does not block `READY`.
2. **Mechanical gate last** — confirm the code is _correct_ (build → type → lint → test → security → diff).

Run reflection before the toolchain: there is no point burning build/test cycles on work that does not satisfy the requirements. Reflection also scopes what "correct" even means for this task.

Reflection also runs the readiness gates' **Spec and design records** check on a plan whose tasks are all `completed`: a cited ADR that is not `accepted` or a stale `docs/ARCHITECTURE.md` after a structure change is an unmet requirement for any plan, and, when the plan is spec-linked, so are a ship step that did not run and lifecycle drift on that change. Lifecycle drift on other changes goes under Drift, without changing the verdict.

If reflection flags unmet requirements or scope drift, the verdict is **NOT_READY** — stop and report those gaps before spending cycles on the mechanical gate. Even a fully green gate stays `NOT_READY` when reflection found unmet requirements.

## Workflow

Activate `readiness-verification` for the gate method and `technical-writing` for the report prose (rule 6 applies: criterion IDs carry their short titles), and route execution to `executor` with read-only inspection by `advisor` where independence is required.

### 1. Discover the project's own gates

Use the commands the repository defines (package scripts, Makefile, CI config) — do not substitute generic equivalents when project-specific ones exist.

**Stack detection and profile delegation.** Detect the stack and defer to the active project's profile verification skill for the exact build/type/lint/test commands — this command stays stack-agnostic and never hard-codes per-language toolchains. If no profile matches, infer the toolchain from the project manifest (`package.json` scripts, `pyproject.toml`, `Makefile`, `go.mod`, `Cargo.toml` targets) and run the equivalent commands rather than skipping the phase. A gate you chose not to run is `BLOCKED`, not `NOT_APPLICABLE`; a manual check with a recorded `WAIVED` status is neither.

### 2. Run each applicable gate

Typical gates, in order of cost: format/lint, type check, unit tests, build, integration/e2e where present, and a targeted behavioral check of the changed feature. Record each as:

- `PASS` — command, scope, and the observable that proves it
- `FAIL` — exact failure output and the affected surface
- `BLOCKED` — what prevents the check from running
- `NOT_APPLICABLE` — why the gate does not apply
- `WAIVED` — only for a manual QA gate tied to a criterion with automated `PASS`: a recorded owner waiver of that check, as the [evidence contract](../../skills/plan-execution/references/evidence-contract.md) defines it

### 3. Behavior over green checkmarks

Type checks and tests verify code correctness, not feature correctness. When the change is user-facing, exercise the actual behavior path; if that is impossible, state so explicitly rather than implying coverage.

### 4. Collect the evidence

Capture the real output of every gate and criterion check under the run state's `evidence/` directory — `.agents/work/<slug>/` for a plan, `.agents/work/<YYYYMMDD>-<scope-slug>/` otherwise; an archived plan is verified into a new plan-less item and is not a plan scope for the verification summary — and write the evidence record (`reports/<stamp>-verify.md`: tested, observed, why enough, omitted), appending a `check` ledger event per gate. Redact secrets before writing. A gate without a captured observable is `BLOCKED`, not `PASS`; a `WAIVED` check cites its ledger event instead. A run scoped to a plan, named or picked, then writes or removes the [verification summary](../../skills/work-planning/references/spec-contract.md#verification-summary) as the spec contract says, also when reflection ended the run before the mechanical gate. A run without that scope writes and removes none, and, on `READY`, names `/ac:verify <plan>` in its Summary line when a work item on the current branch has a spec-linked plan.

## Output

```text
Verdict: READY | NOT_READY | INCONCLUSIVE
Plan: <slug and status, with "picked" when no argument named it | none>
Criteria (when a spec is linked):
  <FR-###|SC-###|US<n>/S<k>|PB-n, or <NNNN>/FR-### for another change's entry>: PASS|FAIL|BLOCKED [missing|partial|contradicts] — <action or check + observable>
  ~~<ID>~~: descoped → <where it went> — <Deviations entry>
Drift: <unrequested behavior found in code, spec text the code contradicts, or lifecycle drift on other changes>
Records: PASS|FAIL|NOT_APPLICABLE — <ship step, ADR status, ARCHITECTURE.md>
Gates:
  <gate>: PASS|FAIL|BLOCKED|NOT_APPLICABLE|WAIVED (manual QA gate only) — <command + observable>
Waived: <criterion — check — owner, date, reason | "none">
Failures: <exact output for each FAIL>
Gaps: <checks that could not run and why>
Evidence: <path to the evidence record>
Summary: <path | removed <path> | kept <path> — <reason> | not written — <reason>; omit when no spec is linked and no work item on the branch has a spec-linked plan>
```

## Next Step

Close the turn by mapping the verdict to one command; use the first line below that matches:

- `READY`, the branch is for delivery, no independent pass is needed first, and none of the next three lines applies → `/ac:pr [base]`; when this run wrote a verification summary, commit the verification summary first, through the `git-workflow` skill's COMMIT mode on request, and when a PR is already open, commit and push it on request instead of `/ac:pr`
- `READY` for a shipped spec-linked change, but no summary was written because the run was not scoped to the plan → squash local fixup commits on request, then `/ac:verify <plan>`
- `READY` for a shipped spec-linked change, but no summary was written because of uncommitted changes → commit and squash local fixup commits on request, then `/ac:verify <plan>` again
- `READY` for a shipped spec-linked change, but no summary was written because the merge test gave no answer → say what the test needs (`gh` installed and authenticated, and a `branch` in the work item), then `/ac:verify <plan>` again
- `READY`, the work needs an independent pass first, and none of the three lines above applies → `/ac:review`; when this run wrote a verification summary, commit it first on request
- `NOT_READY` after the change merged, or for an archived plan → a new change through `/ac:spec`, or `/ac:fix` for a defect
- `NOT_READY` only because the ship step of a `completed` spec-linked plan did not run → `/ac:implement <plan>`, which runs only the ship step
- `NOT_READY` because the spec text itself is wrong, before the change merges → `/ac:implement <plan>` to [amend](../../skills/work-planning/references/spec-contract.md#amending-after-approval) the spec on the user's decision
- `NOT_READY` with a `missing` or `partial` gap before the change merges → `/ac:implement <plan>` to reopen a `completed` plan, or to resume one that is still `in_progress` or `blocked`; descoping happens there, on the user's decision. In a run without a plan: `/ac:implement <request>` for a clear scoped request, otherwise `/ac:plan <request>`
- `NOT_READY` from a failing gate or a `contradicts` gap that the code causes → `/ac:fix <failing gate>`; before the change merges, the user may route a `contradicts` gap to `/ac:implement <plan>` instead, so the fix lands as a Convergence task
- `INCONCLUSIVE` → name the blocked gate and what would unblock it, then stop

Name exactly one recommendation. Never fix failures inside this command. When this run removed a verification summary, also say that the removal is an uncommitted deletion: the user commits it with the repair as a normal commit before the next `/ac:verify <plan>`, and a fixup commit is squashed before that run, because an autosquash after it makes the summary stale.

Under the recommendation, add a `/goal` line as the [next-step reference](../../skills/plan-execution/references/next-step.md) defines, matching the verdict's recommendation, for example:

- `/ac:pr` → `/goal every check on the draft PR for <branch> is green`
- `/ac:review` → `/goal /ac:review reports approve or approve-with-nits`
- `/ac:implement <plan>` → `/goal every Convergence task in <plan> is done and /ac:verify reports READY`
- `/ac:implement <plan>`, to amend the spec → `/goal the amended entries of <spec> have evidence and /ac:verify reports READY`, set after the user decides the amendment
- `/ac:implement <plan>`, for a ship step that did not run → `/goal the change of <plan> is shipped and /ac:verify reports READY`
- `/ac:fix` → `/goal <failing gate> passes and /ac:verify reports READY`
- `/ac:spec` → `/goal <spec> records the change with no open [NEEDS CLARIFICATION] marker`
- `/ac:verify <plan>` → `/goal /ac:verify <plan> reports READY and writes the verification summary`, set after the user commits or squashes, when the recommendation asks for that first

When this run wrote a verification summary, set the `/ac:pr` or `/ac:review` goal after the user commits the summary; when a PR is already open, the recommendation is the user's commit and push, so add no `/goal` line.

## Boundaries

- Verification only — do not fix failures here; route them to `/ac:fix`. The evidence record, ledger events, and the work item's `state.json` (created with the item, or its `updated_at` refreshed) are the only writes, with one exception: the [verification summary](../../skills/work-planning/references/spec-contract.md#verification-summary) is the one project file this command writes or removes, and only in a run scoped to the plan.
- Never report `READY` with a failing or skipped required gate, or with a spec criterion lacking evidence; a recorded `WAIVED` check is not skipped, and a struck-through descoped entry needs no evidence.
- Do not weaken, skip, or mark tests as expected-failure to force a green result.
