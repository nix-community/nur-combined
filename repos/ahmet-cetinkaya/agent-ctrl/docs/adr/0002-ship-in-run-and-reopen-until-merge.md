---
status: accepted
date: 2026-11-28
---

# 0002. The ship step stays in /ac:run; changes reopen until they merge

- **Context:** `/ac:run` runs the ship step (status `shipped`, living-spec merge, move to `archive/`) as the last item of its final verification, before the independent `/ac:verify`. A later `NOT_READY` result, or a PR review finding, had no legal repair path: archived specs were never edited, and a completed plan had no way back.
- **Decision:**
  - Keep the ship step in `/ac:run`.
  - Archived specs become immutable only once the change has merged (the PR that delivers it to the final target has merged: the umbrella PR under phased delivery).
  - Before that, a recorded `missing` or `partial` gap, or a finding the user routes to the plan, reopens it: the plan goes from `completed` to `in_progress` with appended Convergence tasks, and the spec goes from `shipped` to `in_progress` and moves back to `specs/changes/`.
  - The next ship step re-merges idempotently by qualified ID.
- **Alternatives:** Run the ship step only after `/ac:verify` reports READY. That needs a second verify to check the ship records, and a reopen path is still needed for PR review feedback after the ship. It was rejected because it adds a step without removing the reopen path.
- **Consequences:**
  - Every verify and review outcome has a repair route.
  - The ship step must be idempotent, which depends on qualified IDs (ADR 0001).
  - The immutability check asks whether the PR into the final target has merged, not where the directory sits.
