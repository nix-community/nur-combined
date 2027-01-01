---
name: ac:spec
description: "Write or refine one behavior spec (what and why, never how) under specs/changes, before any plan."
argument-hint: "<intent | spec> [--capability <name>] [--checklist <domain>]"
---

# `/ac:spec` — Specify Behavior

Captures the intended behavior of one change as a testable spec that the user approves before design begins. The spec is the contract for `/ac:plan`; no product code, no plan, and no technology decisions are written here.

## Usage

```
/ac:spec <intent>                 # new change: write specs/changes/active/<NNNN>-<slug>/SPEC.md
/ac:spec <spec>                   # existing draft: clarify and refine it in place
/ac:spec <intent> --capability <name>   # name the target capability; a new one is asked first
/ac:spec <spec> --checklist <domain>   # requirements-quality checklist for one domain
```

The [flags rule](../../skills/plan-execution/references/run-state.md#flags) applies: `--capability` and `--checklist` are optional, a sentence with the meaning of a flag has the same effect, and a `--name` that is addressed to this command and that it does not list is an error.

`<spec>` is a path, a change number, or `<NNNN>-<slug>`, as the spec contract's [Naming a spec](../../skills/work-planning/references/spec-contract.md#naming-a-spec) says.

## Workflow

Activate `work-planning` in **Spec First** mode and `technical-writing` for the spec prose, and route the request to `planner`.

### 1. Repository before questions

Run the spec contract's [legacy spec layout check](../../skills/work-planning/references/spec-contract.md#legacy-spec-layout) first. Then read the project's instruction files and any living spec under `specs/living/` for the affected capability. Read current behavior, vocabulary, and constraints directly, with `explorer` only when finding them needs a broad search; use `researcher` only when an external product or API fact materially shapes the requirements. An existing convention beats a question every time.

Before a new change takes a number, and before you route to `planner`, look in the main session for a change with the same intent under `specs/changes/active/`, `specs/changes/parked/`, and `specs/changes/archive/`. When one exists, report its path and status and never write a second change spec:

- `draft` → refine it (step 5).
- `approved` or `in_progress` → amend it, as step 5 says; when the amendment rule refuses the request as a new change, the request is not the same work, so continue with a new change spec.
- Parked → ask the user about unparking.
- Archived and not merged → amend it through `/ac:implement <plan>`; when the amendment rule refuses the request as a new change, or the plan is under `.agents/archive/`, it is not the same work, so continue with a new change spec.
- Archived and merged → not the same work: new behavior is a new change, so continue.

### 2. Settle the direction before writing

Write no file until the direction is clear. When the intent arrives as a solution ("add X"), ask what problem it solves and for whom, and restate it as the outcome that matters. When several product directions are plausible, present two to four distinct alternatives with benefits, costs, risks, and reversibility, recommend one, and let the user choose; use `advisor` for a genuine high-impact tradeoff. Ask one focused question about the direction at a time and stop as soon as the intent can be specified; the questions about the content of the spec come in step 4. If the idea does not survive this step, say so and create nothing.

Settle the capability in this step too, as the spec contract's [Choosing a capability](../../skills/work-planning/references/spec-contract.md#choosing-a-capability) says: show the known capabilities, target the narrowest one that covers the behavior, ask before a new one, and pass the result to `planner`.

### 3. Write the change spec

Create `specs/changes/active/<NNNN>-<slug>/SPEC.md` following the spec contract: intent, prioritized user stories with a priority reason, an independent test, and Given/When/Then scenarios, `FR-###` requirements in EARS form, the user experience (or `none — no user interface`), key entities when data is involved, measurable `SC-###` success criteria, edge cases, assumptions, and out-of-scope boundaries. If no user flow can be identified, stop and say so instead of writing a spec; a change with no observable behavior change is the exception and uses the contract's small form for it. Use the contract's `shape: small` when its limits hold, and use the capability settled in step 2. `<NNNN>` is the next unused number across `specs/changes/active/`, `archive/`, and `parked/`; `<slug>` is two to four kebab-case words.

When the change alters an existing capability, write the requirements as `ADDED`, `MODIFIED`, and `REMOVED` deltas against the living spec, citing existing entries by their [qualified IDs](../../skills/work-planning/references/spec-contract.md#requirement-ids), and add at least two `PRESERVED` statements naming behavior that must keep working. For behavior that has no living-spec entry yet, follow the contract's rule: `ADDED`, plus `PRESERVED` statements observed from the current code.

Adopt defensible defaults and record them under Assumptions. Mark only what a default cannot settle with `[NEEDS CLARIFICATION: …]`, at most three.

### 4. Self-check

Run the requirements checklist and the hostile-reader pass from the spec quality reference, fixing findings in place for at most three rounds, and write the result to `checklists/requirements.md` beside the spec. When the spec breaks the spec contract's Size rule, recommend the split with the surviving questions; a declined split is recorded under Out of scope. Then the main session runs one read-only `advisor` session for an independent read, with three inputs: the spec path, `checklists/requirements.md`, and the spec quality reference. It runs for every `shape: full` spec, and for a `shape: small` spec only when the spec touches security, privacy, authorization, or persistent data. The main session resumes the planner with the findings, then asks the surviving questions in the reference's question format: for a new spec, the three of highest priority in one message, and the rest become Assumptions; for a refinement, one at a time, as step 5 says. The main session then resumes the planner with the answers, and the planner folds them into the spec and re-evaluates the checklist.

### 5. Refine an existing spec

When given a `<spec>`, follow the spec quality reference's refinement protocol: rate the coverage taxonomy, ask at most five questions one at a time for `Partial` or `Missing` areas, write each answer into the owning section and the `## Clarifications` log immediately, list unresolved high-impact areas as Deferred, and re-evaluate `checklists/requirements.md`. A spec that is `approved` or later is not refined in place, and the planner never amends it. Until the change merges, an entry of it changes only by an [amendment](../../skills/work-planning/references/spec-contract.md#amending-after-approval), on the user's decision: the main session amends an `approved` spec whose plan has not started, and `/ac:implement <plan>` amends an `in_progress` or `shipped` one, or one that is `approved` again after an unpark while its plan has started. New behavior is a new change, and removing scope follows the spec contract's Descoping rule.

### 6. Domain checklist on request

With `--checklist <domain>`, write or extend `checklists/<domain>.md` beside the spec following the spec checklist reference: questions that test the requirements text, never the implementation, left unchecked for the reviewer. Do not change the spec in this mode.

### 7. Leave it as a draft

The spec keeps `status: draft`. Say plainly that only explicit user approval changes it to `approved`; on that message the main session, never the planner, writes `status: approved`, `approved_by`, and `approved_at` as the spec contract's lifecycle says, and that approval covers the intent, not the risky operations a later plan may propose.

## Output

Open the spec in the browser and start with the plain summary and the link, as [Presenting for approval](../../skills/work-planning/references/presenting-for-approval.md) says, for a new and for a refined spec; the main session does this, not the planner. Then, briefly: its capability and whether it is new, the user stories with their priorities, the count of requirements and success criteria, adopted assumptions, the requirements checklist result (passing count, failing items), any open `[NEEDS CLARIFICATION]` markers, and, after a refinement, the questions answered and any Deferred areas.

## Next Step

Close the turn with the spec path and the recommended next command:

- Markers, failing checklist items, or `Partial` areas remain → answer them, or `/ac:spec <spec>` to refine
- The spec touches a high-risk domain (security, privacy, data, accessibility) and needs a reviewer pass → `/ac:spec <spec> --checklist <domain>`
- Spec is complete and you agree with it → approve it, then `/ac:plan <spec>`; for an unparked change whose plan has started, approve it, then `/ac:implement <plan>` to resume that plan
- The spec is `approved` or later and an entry must change before the merge → state the amendment for the user's decision; for an `approved` spec whose plan has not started, the main session applies it, then `/ac:plan <spec>` to revise the plan; an `in_progress` or `shipped` spec, or one that is `approved` again after an unpark while its plan has started, takes it through `/ac:implement <plan>`
- A solution or library choice blocks the intent → `/ac:research <question>` first
- The direction could not be settled → state the blocking owner-decision and stop

When the spec is large or hard to review from the file alone, also offer `/ac:doc <spec> --type explainer` for a readable HTML view before approval. Offer it; do not generate it unasked.

Name exactly one recommendation. Never chain commands automatically.

Under the recommendation, add a `/goal` line as the [next-step reference](../../skills/plan-execution/references/next-step.md) defines, matching the recommendation, for example:

- Refine → `/goal <spec> has no open [NEEDS CLARIFICATION] marker and its requirements checklist passes`
- `--checklist <domain>` → `/goal the <domain> checklist for <spec> exists and every item cites an ID or Gap`
- `/ac:plan` → `/goal <plan> exists with no open owner-decisions`, set after the user approves the spec; to revise a plan after an amendment, `/goal <plan> follows the amended spec with no open owner-decisions`, set after the user decides the amendment
- `/ac:implement <plan>`, to amend an `in_progress` or `shipped` spec → `/goal the amended entries of <spec> have evidence and /ac:verify reports READY`, set after the user decides the amendment
- `/ac:implement <plan>`, to resume the plan of an unparked change → `/goal every task in <plan> is done and /ac:verify reports READY`, set after the user approves the spec
- `/ac:research` → `/goal /ac:research returns an Adopt, Extend, Compose, or Build recommendation for <question>`
- `/ac:doc <spec> --type explainer`, when offered → `/goal the explainer of <spec> is shown or written`

## Boundaries

- Do not write product code, a plan, or technology choices; the plan owns the how.
- Do not edit a spec under `specs/changes/archive/` or a living spec under `specs/living/`; new behavior is a new change.
- Do not approve the spec or move it past `draft`; only the user does, and on that explicit message the main session, never the planner, writes `status: approved`, `approved_by`, and `approved_at`. Park or unpark a spec only on the user's decision, as the spec contract's lifecycle says.
- Do not commit or push.
