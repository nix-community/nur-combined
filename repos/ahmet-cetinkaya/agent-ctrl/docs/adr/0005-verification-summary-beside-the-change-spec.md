---
status: accepted
date: 2026-12-14
---

# 0005. A committed verification summary lives beside the change spec

- **Context:** `/ac:verify` proves every criterion of a spec and writes the result to `.agents/work/<id>/reports/`, which is git-ignored. The plan is temporary too (owner decision of 2026-11-28). After a change ships, the repository shows the spec and the tests, but nothing shows which check proved which criterion, or that the change was verified at all. The owner asked for a record of what was checked, how, and with what result, kept in the change directory. AI Native Engineering Workspace keeps such a table in its committed plan and stores no output (decision ANEW-0006, "Evidence is referenced, not stored").
- **Decision:**
  - On a `READY` verdict for a shipped, unmerged, spec-linked change whose state is committed, a `/ac:verify` run scoped to the change's plan writes `specs/changes/archive/<NNNN>-<slug>/verification.md`: the commit it verified, one row per criterion with what was checked, how, and the result, then the gates and the waived checks.
  - Rows are pointers: a test name or a command that can be run again. Raw output, local paths, and secrets stay out of every cell; raw output stays under `.agents/work/<id>/evidence/`.
  - Only a `/ac:verify` run scoped to the plan writes or removes the file. A later `NOT_READY` or `INCONCLUSIVE` run of that kind removes it, and so does a reopen.
  - `/ac:pr` stops when a delivered change has no summary, or when the summary's commit is not an ancestor of `HEAD`, or when a file outside `specs/` changed since that commit. For such a change this row is the readiness gate of `/ac:pr`.
  - This reverses, for this one file, the 2026-11-28 exclusion "Committing plans or verification records".
- **Alternatives:**
  - (b) The ship step of `/ac:run` writes the summary. It needs no exception to the read-only rule of `/ac:verify` and no extra commit, but the committed result then comes from the session that built the change. The owner declined it on 2026-12-14.
  - (c) Commit the full verification report. It cites local evidence paths and is written for every verdict.
  - (d) Keep the table in a committed plan, as ANEW does. Plans stay temporary.
  - (e) Judge staleness by the commit that last changed the summary's path. A commit made between the verification and the summary commit passes, and a rename of the change directory resets the test.
- **Consequences:**
  - A reviewer and a later reader can see how each criterion was proven without access to the machine that ran the checks.
  - `/ac:verify` writes one project file. Its contract must name that single path and that single command, and every other project file stays read-only for a verification.
  - The delivery order of a spec-linked change becomes: commit, `/ac:verify`, commit the summary, `/ac:pr`. A verification of uncommitted changes gives a verdict and no summary.
  - A change under `specs/` after the verified commit is not detected. A commit that changes only documentation outside `specs/` makes the summary stale. A rebase or a squash after the `/ac:pr` gate leaves the verified commit outside the branch history.
  - A `/ac:verify` run without the plan as its scope gives a verdict and no summary, and names the command that writes one.
  - Commands and observables are now committed text, so the rule against secrets applies to the whole file.
