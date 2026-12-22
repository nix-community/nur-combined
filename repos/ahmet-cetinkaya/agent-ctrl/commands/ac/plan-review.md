---
name: ac:plan-review
description: "Review a plan before it runs, with mechanical checks and an adversarial read, and return one verdict with amendments."
argument-hint: "[plan | pasted plan] [--deep]"
---

# `/ac:plan-review` — Adversarial Plan Review

Challenge a plan before implementation. Surface hidden assumptions, dependency conflicts, missing owner-decisions, unsafe operations, and unverifiable tasks. Validation does not silently rewrite or approve the plan.

## Usage

```
/ac:plan-review [plan | pasted plan]   # omit to pick the current branch's plan when exactly one is eligible; asks for the depth when the plan crosses a risk boundary
/ac:plan-review <plan> --deep          # two independent advisor sessions
```

The [flags rule](../../skills/plan-execution/references/run-state.md#flags) applies: `--deep` is optional, a sentence with its meaning has the same effect, and a `--name` that is addressed to this command and that it does not list is an error.

## Workflow

Activate `risk-review`. Verify repository claims with direct reads and searches; use `explorer` only when a claim needs a broad search, and `researcher` only for an external API, dependency, platform, or operational assumption the repository cannot settle. Apply `secure-engineering` when risk triggers are present.

Run the [legacy check](../../skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout) before any plan or run-state access. The run-state reference's [Naming a plan](../../skills/plan-execution/references/run-state.md#naming-a-plan) decides which plan the argument names and which is picked when there is none. A sentence that has the effect of a flag is taken out of the argument first, as the flags rule says; of what is left, pasted text of several words is a pasted plan, and a one-word argument that names no plan is an error that lists the plans of the current branch.

### Two lanes, one advisor session by default

Every round has two lanes. Record the [plan body digest](../../skills/plan-execution/references/run-state.md#plan-body-digest) first. A pasted plan has no file, so it has no digest: both lanes read the pasted text, the adversarial lane receives that text verbatim in place of the plan path and the digest, the digest checks below do not apply, and the report writes `none (pasted plan)` for the digest.

- **Executability lane** — step 1, plus: every referenced file, symbol, and command exists; each task can start from what the plan gives it; no tasks contradict each other; every task's QA names a tool, concrete steps, and an expected observable. Block only on findings that meet the blocking bar in step 6, and report every one that does, each specific and actionable. These checks are mechanical: run them yourself with direct reads and searches — no agent.
- **Adversarial lane** — steps 2–5, in one `advisor` session that receives only the plan path, the digest, and this lane contract — never your executability findings or conclusions.

Use two separate `advisor` sessions, one per lane, only when `--deep` is given, the user asks in words for high accuracy or a deep review, or the user chooses them in the depth question. A risk boundary alone does not add a session: execution already requires an independent `advisor` review of risky changes. When the plan crosses a risk boundary (security, auth, sensitive data, schema or migration, shared API, CI, or a critical user-facing flow) and no depth was given, by the flag or in words, the command asks before the first round, as the [flags rule](../../skills/plan-execution/references/run-state.md#flags) says: one `advisor` session, or two independent sessions, with two as the recommended option. Three cases get no question: a depth was given; the plan is archived and no depth was given, which keeps one session; and the runtime cannot ask, which keeps one session, says so in the report, and suggests rerunning with `--deep`. Never use more than two advisor sessions in one round.

The advisor does not hash: after it returns, the main session recomputes the body digest, and the round is `INCONCLUSIVE` if it differs. A lane that fails or returns no verdict makes the round `INCONCLUSIVE`, never a pass.

### 1. Validate structure and status

Check that the plan names its Goal, Context, Decisions, Scope in/out, numbered tasks, dependencies, per-task acceptance criteria, QA/evidence, and final verification. A draft may contain explicit owner blockers; an approved plan may not. When `commits` is `per-task` or `per-phase`, the Commit strategy section must map every task to one commit with the files it stages and a proposed message.

When the plan carries `spec:`, also run a coverage pass against that spec: the spec must be `approved`, or later for a plan that has started, with no open `[NEEDS CLARIFICATION]` marker; every `FR-###`, `SC-###`, `US<n>/S<k>`, and `PB-<n>` must appear in the Traceability table with a task and an evidence source; every task must trace to a criterion or state why it exists; and no task may contradict a requirement or a preserved behavior. Report uncovered criteria and unrequested tasks as blocking findings: each conflicts with the Traceability rule of the plan contract, which is an explicit requirement under the bar of step 6. Then scan spec and plan together for: near-duplicate requirements; vague adjectives or placeholders without an observable; requirements missing an object or a measurable outcome; success criteria that need buildable work (performance, security, availability) but have no task; terminology drift and entities named in one artifact but absent from another, including the design artifacts; data-model rules or contract operations that trace to no requirement or that no task cites, and task text that contradicts one; conflicting requirements; and task order that contradicts dependencies. A finding of this scan blocks only under the blocking bar in step 6.

### 2. Bust assumptions

For every material assumption ask:

- What evidence supports it?
- What breaks if it is false?
- Is it a reversible implementation default or an owner-decision?
- Does current repository state or authoritative documentation contradict it?

### 3. Trace dependencies and write ownership

Check for circular/missing dependencies, tasks whose outputs are consumed before they exist, unsafe parallel write sets, and shared files such as manifests, lockfiles, generated outputs, settings, migrations, or plans that need exclusive ownership.

### 4. Attack feasibility and failure paths

Evaluate resource and compatibility constraints, partial failure, retries/idempotency, concurrency, data integrity, migration/rollback, security and abuse paths, shared/public API impact, observability, and operational recovery. Verify important claims against code or authoritative sources rather than grading prose alone.

### 5. Challenge verification

Every task needs a binary observable and a realistic evidence source. Reject tautological tests, vague “works/secure/robust” criteria, dry runs standing in for required real execution, and final verification that cannot detect the failure it claims to cover.

### 6. Produce amendments and verdict

Merge the two lanes: the round verdict is the worse of the two, and `VALID` requires both lanes to return `VALID`. Return concrete amendments at the owning task/decision, preserving intentional scope. Do not inflate confidence into a pseudo-precise percentage.

A finding is blocking only when it cites concrete evidence for one of: a conflict with an explicit requirement or accepted decision, an existing failing regression, a reproducible broken flow, a concrete security, data-loss, or compatibility risk, or a conflict with an external API, provider, or release contract. Everything else — speculative hardening, durability, or edge cases the accepted scope never required — is a non-blocking improvement, and a plan whose only findings are non-blocking is `VALID`. Fixes take the smallest edit that resolves the cited blocker and never grow scope.

A re-review of an amended plan reruns the executability checks yourself and continues the same advisor session with the new digest and the fix summary when the runtime can continue an agent; it starts a fresh session only when it cannot or the earlier session is gone. A lane that returned `VALID` with no blocker is not rerun unless the fix touched what it approved. The re-review checks only the earlier blocking findings, regressions the fixes introduced, and new findings that meet the blocking bar; it does not rediscover the plan. After three rounds without `VALID`, stop and ask the user to continue, accept, or adjust.

For a plan file, record each lane's verdict, the round, and the digest in the plan's work directory `.agents/work/<slug>/` (`state.json` review receipts and a `plan_review` ledger event). A plan that is already archived gets the verdict, and its receipts go to a new plan-less item (`.agents/work/<YYYYMMDD>-<scope-slug>/`) per the run-state contract's Archive rules; archived items are never edited. Any later change to the plan body invalidates both receipts; before reporting `VALID`, recompute the body digest and require it to match the reviewed digest. `/ac:implement` reads the latest receipt when the plan starts. A pasted plan gets the verdict without receipts.

## Output

```markdown
# Plan Review Report

## Verdict

VALID | VALID_WITH_CHANGES | INVALID | INCONCLUSIVE

Confidence: HIGH | MEDIUM | LOW

Plan: <slug or path, and status, with "picked" when no argument named it | pasted plan>

## Lanes

Executability: <verdict> · Adversarial: <verdict> · Round <n> · Plan sha256 <digest>

## Blocking Findings

## Spec Coverage (when a spec is linked)

## Non-Blocking Improvements

## Assumptions and Evidence

## Dependency / Write-Set Analysis

## Risk, Rollback, and Observability Gaps

## Verification Gaps

## Required Amendments

## Residual Risks
```

## Next Step

Close the turn by mapping the verdict to one command; use the first line below that matches:

- An archived plan, whatever the verdict → report the verdict and stop: `/ac:implement` rejects an archived plan, so no line below applies, and no `/goal` line is added
- The gap is in the spec, not the plan → state the [amendment](../../skills/work-planning/references/spec-contract.md#amending-after-approval) for the user's decision, then `/ac:plan <spec>` to revise the plan, or `/ac:implement <plan>` when the plan has started
- `VALID` on a plan that crosses a risk boundary, reviewed without `--deep`, and the depth question was not asked → `/ac:plan-review <plan> --deep` before approval
- `VALID` → approve the plan, then `/ac:implement <plan>`
- `VALID_WITH_CHANGES` → apply the amendments via `/ac:plan <request>`, where the request names this plan and the amendments; it revises a `draft` plan, or an `approved` plan that has not started, and writes no second one, then re-review if the changes were material; for a plan that has started, report the amendments to the user, leave the plan unchanged, and stop
- `INVALID` → `/ac:plan <request>` to redesign this plan from the blocking findings, under the same split: for a plan that has started, report the amendments to the user, leave the plan unchanged, and stop
- `INCONCLUSIVE` → name the missing evidence and stop

Name exactly one recommendation. Never approve or execute the plan yourself.

Under the recommendation, add a `/goal` line as the [next-step reference](../../skills/plan-execution/references/next-step.md) defines, matching the verdict's recommendation, for example:

- `VALID` → `/goal every task in <plan> is done and /ac:verify reports READY`, set after the user approves the plan
- `VALID` that needs `--deep` → `/goal /ac:plan-review <plan> --deep reports VALID`
- `VALID_WITH_CHANGES` or `INVALID`, for a plan that `/ac:plan` revises → `/goal <plan> carries the required amendments and /ac:plan-review reports VALID`
- Gap in the spec, plan not started → `/goal <plan> follows the amended spec with no open owner-decisions`, set after the user decides the amendment
- Gap in the spec, plan started → `/goal the amended entries of <spec> have evidence and /ac:verify reports READY`, set after the user decides the amendment

## Boundaries

- Read-only on the plan: do not implement, edit the plan, approve it, or change its status. The only writes are the review receipts in the run state.
- Do not invent blockers or require ceremony unrelated to actual risk.
- If the user wants amendments applied to a plan that has not started, hand back to `/ac:plan`.
