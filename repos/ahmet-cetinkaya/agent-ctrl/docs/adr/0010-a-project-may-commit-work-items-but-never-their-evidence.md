---
status: accepted
date: 2026-12-21
---

# 0010. A project may commit its work items, but never their evidence

- **Context:**
  - The run-state contract said that runtime state is local and never committed. A half-done work item could therefore not continue on another machine or with another person.
  - The plan is a temporary working file (ADR 0009). The owner wants each project to decide whether its work items are shared.
  - ADR 0005 rests on git-ignored run state: its stale test excludes only `specs/`, and plans stay out of every commit. This ADR relaxes both.
  - `evidence/` holds captured raw output. `reports/` quotes failures and observables. The evidence contract requires redaction, but a commit puts what redaction misses into the history.
- **Decision:**
  - `.agents/work/` and `.agents/archive/` are git-ignored by default.
  - A project may track them. The `evidence/` and `reports/` folders of every work item then stay ignored, with the patterns `.agents/work/*/evidence/`, `.agents/work/*/reports/`, `.agents/archive/*/*/evidence/`, and `.agents/archive/*/*/reports/`. The patterns are narrow, so a committed `.agents/skills/` keeps folders of these names.
  - When `.agents/work/` is not ignored, the first write to a work item checks that its `evidence/` and `reports/` are ignored. When either is not, it says so once and recommends either the default or the four lines.
  - The archive sweep of `/ac:pr` moves an item only when its `evidence/` and `reports/` stay ignored at the archive path. When `.agents/work/` or `.agents/archive/` is tracked, the sweep reports the move as an uncommitted change for the user to commit.
  - The stale test of the verification summary excludes `.agents/work/` and `.agents/archive/`, so committed run state does not make a summary stale. The clean-tree checks of `/ac:pr` and of the verification summary continue to exclude them.
- **Alternatives:**
  - (b) Never commit runtime state, as before. It is the safest option, but no work item can continue on another machine.
  - (c) Commit everything, `evidence/` included. It is the simplest rule, but every captured output goes into the history.
  - (d) Commit only `plan.md`. The plan travels, but `state.json`, `ledger.jsonl`, and `notepad.md` stay behind, so a resume on the other machine has no state.
- **Consequences:**
  - On another machine, a tracked work item has its plan, state, ledger, and notepad, but no evidence and no reports. A verification there runs its checks again.
  - `ledger.jsonl` carries short observables. The redaction rule of the evidence contract applies to them.
  - `/ac:pr` continues to summarize the plans in the PR body. Without `reports/`, it takes the waived checks from the ledger.
  - Known limits: `/ac:doc` asks before it writes an explainer into a tracked work item; the archive sweep archives only the user's own PRs; the slug-collision check does not see work items on other branches.
