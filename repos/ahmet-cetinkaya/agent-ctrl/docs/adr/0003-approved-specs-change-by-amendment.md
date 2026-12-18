---
status: accepted
date: 2026-12-07
---

# 0003. An approved spec changes by amendment until it merges

- **Context:** After approval, the spec contract allowed only one change to an entry: Descoping. Two defects followed:
  - `/ac:run` records a deviation under `## Deviations` and asks the user, but the requirement text stays as it was. The ship step drops Deviations, so an accepted deviation leaves the living spec false.
  - `/ac:verify` sends a wrong spec to `/ac:spec <spec-path>`, and `/ac:spec` refuses to refine a spec that is `approved` or later.

  AI Native Engineering Workspace handles the same case with its recovery ramp R-08 (Spec changed mid-work): update the spec first, then a delta plan, then approval. Spec Kit has no command for it and tells the team to revise the artifacts by hand.
- **Decision:**
  - Until the change has merged, an entry of an approved spec changes only by an amendment: the user's explicit decision, applied by the main session.
  - The revised text replaces the entry in place and keeps its ID. `## Deviations` records the old text, the reason, the date, and who decided.
  - The spec keeps its status and its first approval fields.
  - The linked plan follows: a plan that has not started returns to `draft` and is revised; a running or reopened plan gets appended Convergence tasks. A task the amendment makes obsolete is struck through when it has not run, and gets a Convergence task that removes or adapts its result when it has.
  - An amendment that adds a user story, changes the capability, or breaks the Size rule is a new change spec.
- **Alternatives:**
  - (b) Return the spec to `draft` and approve it again. It resets a running plan and repeats the whole approval for one sentence.
  - (c) Allow only a new change spec. A change cannot modify an entry of an unshipped change (ADR 0001), so the wrong text must ship first, and the living spec is false until the second change ships.
- **Consequences:**
  - Every deviation ends in one of three recorded decisions: keep the requirement, amend it, or descope it.
  - The living spec merge needs no new rule, because the entry text is correct before the ship step runs.
  - An amended spec differs from the text the user first approved. The Deviations record is the audit trail, so it must never be rewritten.
  - After merge nothing changes: new behavior is a new change, and a defect goes to `/ac:fix`.
