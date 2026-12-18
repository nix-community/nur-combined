---
status: accepted
date: 2026-12-07
---

# 0004. A spec-driven project triages work by behavior, not by size

- **Context:** Only a spec-linked plan keeps the living spec true. `/ac:fix`, a direct `/ac:run` request, a `/ac:plan` request without a spec, `/ac:pr-address`, and an ordinary `lead` session change behavior without reading `specs/`. A "fix" can then reverse a behavior the living spec requires, and nothing records it. AI Native Engineering Workspace closes the same gap with its change-request triage (decision ANEW-0003): a behavior test and a blast-radius test decide the lane, never the size of the request. Spec Kit's bug extension has a narrower form: the assessment verdict "invalid / not a bug" for expected behavior.
- **Decision:**
  - A project is spec-driven when its root holds `specs/changes/`.
  - In a spec-driven project, a change to product code or behavior that no unmerged spec-linked change owns runs one lane triage before the first edit, in this order:
    - (a) the current behavior deviates from what was agreed: `BUG`, repaired by `/ac:fix` without changing the agreed entry;
    - (b) the change alters a criterion or needs a new one: `CHANGE`, which starts at `/ac:spec`;
    - (c) the change edits code that more than one caller uses: `CHANGE`, even when (b) said no;
    - otherwise `TRIVIAL`, and the invoked command continues.
  - A spec-linked change that has not merged owns its plan's tasks and every verify gap, review finding, and PR finding on its diff. Owned work is not triaged and keeps that change's existing routes: a defect fix, a Convergence task for a `missing` or `partial` gap or a finding the user routes to the plan (ADR 0002), or an amendment when it alters a criterion (ADR 0003).
  - The spec contract defines the triage once. `lead`, `/ac:fix`, `/ac:run`, `/ac:plan`, and `/ac:pr-address` link to it.
  - The owner chose the full rubric on 2026-12-07, for spec-driven projects only.
- **Alternatives:**
  - (b) A contradiction-only test: stop only when the request makes an existing living-spec entry false. It is cheaper, but new behavior and shared-code changes still bypass the spec, so the living spec stays incomplete.
  - (c) No check. The living spec drifts with every fix.
  - (d) An explicit mode line in the project instruction files instead of the `specs/changes/` test. It needs a new configuration surface, and the directory already shows the choice.
- **Consequences:**
  - In a spec-driven project, new behavior always gets a spec, and a shared-code change with no behavior change gets a small spec whose proof is its preserved behavior.
  - Small work pays one triage statement. The `TRIVIAL` lane keeps it cheap.
  - A project without `specs/changes/` behaves exactly as before.
  - The verdict rests on the session's reading of the specs and a caller search. The user can overrule it, and the report names the override.
