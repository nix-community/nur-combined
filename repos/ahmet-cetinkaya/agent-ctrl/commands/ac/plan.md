---
name: ac:plan
description: "Write one decision-complete plan under .agents/work without implementing it."
argument-hint: "<request | spec>"
---

# `/ac:plan` — Plan Work

Turns an underspecified request into one decision-complete plan file that `/ac:implement` can carry out without follow-up questions. No product code is written.

## Usage

```
/ac:plan <request>
/ac:plan <spec>            # derive the plan from an approved spec
```

## Workflow

Activate `work-planning` and `technical-writing` for the plan prose, and write the plan yourself, in this session: discovery, the interview, and the plan build on each other, and only this session can ask the user directly — subagents have no question tool. Do not route the request to `planner`.

Run the [legacy check](../../skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout) before any plan or run-state access.

An argument in a form of the spec contract's [Naming a spec](../../skills/work-planning/references/spec-contract.md#naming-a-spec) (a path to a `SPEC.md` or to its directory, a change number, or `<NNNN>-<slug>`) is a `<spec>`, and step 4 applies. Any other argument is a request.

### 1. Repository before questions

Inspect project instructions, existing patterns, configs, and conventions first. An existing convention beats a question every time. Do this reading yourself; use `explorer` only when finding something needs a broad search, and `researcher` only for an external contract the repository cannot settle. Route genuine architecture tradeoffs to `advisor`.

In a spec-driven project (its root holds `specs/changes/`), a request that names no `<spec>` and is not the amendments of a `/ac:plan-review` report on an existing plan first runs the work-planning spec contract's [lane triage](../../skills/work-planning/references/spec-contract.md#lane-triage), unless an unmerged spec-linked change owns the work. Owned work gets no new plan: it keeps the routes of that change, and a repair too large for them goes to `/ac:implement <plan>` as a Convergence task, on the user's decision. `CHANGE` goes to `/ac:spec` before any plan. A `BUG` repair too large for `/ac:fix` is planned without a spec, with the agreed entry as an acceptance criterion. `TRIVIAL` is planned as requested.

### 2. Interview only for what evidence cannot settle

Ask about scope boundaries, intended behavior the code cannot reveal, constraints, and the definition of done. Batch questions — three sharp questions in one message beat nine rounds of one. State inferable assumptions instead of asking about them.

### 3. Write exactly one plan

Write `.agents/work/<slug>/plan.md` with `status: draft`, containing: a human Summary first (written last), Goal, Context (paths and constraints found), Decisions (each resolved ambiguity), Scope in/out, numbered tasks with dependencies and per-task acceptance criteria, QA/evidence expectations, and final verification. Every task must be independently verifiable — if its acceptance criteria cannot be stated, it is not specified well enough yet. Write an ADR for a real design tradeoff, and add a `docs/ARCHITECTURE.md` task for a structure change, as the plan contract says. Write the work item's initial `state.json` beside the plan, with `branch` (omitted on a detached HEAD), as the [run-state reference](../../skills/plan-execution/references/run-state.md) says: a command that is given no plan finds the plan through it.

Keep unresolved user-owned decisions as explicit blockers inside the plan.

When the request names an existing plan, by its slug or its path, and asks to amend it, for example with the amendments of `/ac:plan-review`, revise that plan and write no second one: edit a `draft`; return an `approved` plan that has not started to `draft` and clear its approval fields, then edit it; for an `in_progress`, `blocked`, or `completed` plan, report the amendments to the user, leave the plan unchanged, and stop.

**Delivery shape.** After discovery, recommend phased delivery only when both hold: the review scope, coupling, risk, or context needed make the total PR not meaningfully reviewable, and coherent phases exist that can each be scoped, tested, and reviewed as their own PR into an umbrella branch. Use no fixed file or line thresholds. Ask the user to choose, and record the choice (or a blocker while undecided) in the same plan; if the user declines, record the concern and keep a single PR. Small or unsplittable work stays a single PR, and a clear small request gets no extra question. Phases group the existing numbered tasks inside the one plan; see the plan contract's "Phased delivery".

**Commit strategy.** Set `commits: none` for small single-PR work without asking. For a multi-task or phased plan, recommend `per-task` or `per-phase` with the other surviving questions and record the answer; see the plan contract's "Commit strategy".

### 4. Plan from a spec

When given a `<spec>` (named as the spec contract's [Naming a spec](../../skills/work-planning/references/spec-contract.md#naming-a-spec) says), first look for a plan whose `spec:` names this change. When one exists, never write a second plan; handle it by its status, as the plan contract does for an amendment: revise a `draft`; return an `approved` plan that has not started to `draft`, then revise it; for an `in_progress`, `blocked`, or `completed` plan, stop and name `/ac:implement <plan>`. A `completed` plan whose change has merged is not this case: new behavior is a new change through `/ac:spec`. Write or revise a plan only from a spec with `status: approved` and no open `[NEEDS CLARIFICATION]` marker — refuse a draft or a parked spec and point back to `/ac:spec`. When the approved spec lacks `approved_by` or `approved_at`, ask the user to confirm the approval, then write the fields. Write the design artifacts beside the spec — always `design.md`, and `data-model.md` and `contracts/` when their condition holds — and cite them from the plan instead of copying them; research notes go to `.agents/work/<slug>/research.md`. Record the path as `spec:` in the plan frontmatter, run the Constitution Check against the project's instruction files under Decisions, carry each open `- Deferred:` line of the spec into Decisions as an adopted assumption or as a blocker, and add a **Traceability** table mapping every `FR-###`, `SC-###`, `US<n>/S<k>`, and `PB-<n>` to the tasks and evidence that prove it. A criterion with no task is a planning gap; a task with no criterion needs a stated reason.

### 5. Gap analysis and review gate

Before presenting the draft, run the skill's gap analysis and fold the findings in. When the user asked for high accuracy or a deep review, or a non-trivial plan rests on defaults adopted for a fuzzy outcome, run the `/ac:plan-review` review instead — its adversarial lane covers the gap analysis, so no separate gap-analysis session runs — and fix its blocking findings under that command's round cap before presenting. Otherwise the review stays an offer.

## Output

Open the plan in the browser and start with the plain summary and the link, as [Presenting for approval](../../skills/work-planning/references/presenting-for-approval.md) says, for a new and for a revised plan. Then, briefly: the task and phase count, anything added beyond the request with a one-line reason (or "none"), how completion will be verified, the review result when one ran, and any user-owned blockers awaiting an answer.

## Next Step

Close the turn with the plan path and the recommended next command:

- Plan is decision-complete and you want an adversarial pass first → `/ac:plan-review <plan>`
- Plan is ready to execute → approve it, then `/ac:implement <plan>`
- Owner-decisions remain → list them and stop; the plan stays `status: draft`
- The request is really about intended behavior, not design → `/ac:spec <intent>` first
- The work is owned by an unmerged spec-linked change, or the request amends a plan that has started → no plan was written; name the route of the owned work or report the amendments, and stop

When the plan is hard to take in from the file alone — phased delivery, many cross-task dependencies, a large traceability table, or a risk boundary — also offer `/ac:doc <plan> --type explainer` for a readable HTML view before approval. Offer it; do not generate it unasked.

Say plainly that `/ac:implement` requires explicit approval — writing the plan is not approval — and, when `commits` is not `none`, that approval also authorizes the listed local commits.

Under the recommendation, add a `/goal` line as the [next-step reference](../../skills/plan-execution/references/next-step.md) defines, matching the recommendation, for example:

- `/ac:plan-review` → `/goal /ac:plan-review reports VALID for <plan>`
- `/ac:implement` → `/goal every task in <plan> is done and /ac:verify reports READY`, set after the user approves the plan
- `/ac:spec` → `/goal <spec> has no open [NEEDS CLARIFICATION] marker and its requirements checklist passes`
- `/ac:doc <plan> --type explainer`, when offered → `/goal the explainer of <plan> is shown or written`

## Boundaries

- Do not edit product code, execute the plan, commit, or push. Approval of a plan with `commits: per-task` or `per-phase` authorizes only those local commits during execution. Do not create branches or PRs while planning; phased-delivery branches and PRs are proposals only.
- Only explicit user approval changes the plan to `status: approved`; on that message the main session writes `approved_by` and `approved_at` as the plan contract says.
- Approval authorizes later execution of the plan, not the risky operations listed inside it — those still need their own authorization at execution time.
