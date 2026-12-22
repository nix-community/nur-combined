---
status: accepted
date: 2026-12-21
---

# 0009. Specs hold the system and the record of each change; work files stay under `.agents/`

- **Context:**
  - The owner set this rule: `specs/` shows a capability and each change to it as a document, and `.agents/` is the temporary area that the agent harness uses while it does the work.
  - The contract broke the rule in three places. `research.md`, `data-model.md`, and `contracts/` were "the plan's" files, but they sat beside the spec. The current contract of a capability was found only by a search of the archived changes. The technical approach and the change-local decisions of a shipped change were kept only in a git-ignored plan and in the PR body.
  - `research.md` has the fields of an ADR (decision, rationale, alternatives). Spec Kit uses the same fields for it.
  - ADR 0008 made the flat file `specs/living/<capability>.md` the default form of a living spec. It rejected a folder for every capability, because no command wrote a file beside a living spec.
  - Spec Kit keeps every file of a feature in one folder, and it has no living spec and no archive. OpenSpec keeps `specs/<domain>/spec.md` as the current truth and archives `design.md` with each change.
- **Decision:**
  - The files under `specs/` are of two kinds:
    - **System description:** `SPEC.md`, `data-model.md`, and `contracts/`. The ship step merges the entities and the contract files of a change into the living spec folder.
    - **Change record:** `design.md`, `checklists/`, and `verification.md`. These stay with the change and go to `archive/` with it.
  - Every plan that is derived from a spec writes `design.md` beside the spec. It holds the technical approach, the affected areas, and the change-local decisions. The plan cites these decisions and keeps only its execution decisions.
  - `research.md` leaves `specs/`:
    - A lasting decision that shapes code beyond the change is an ADR.
    - A change-local decision is an entry in `design.md`.
    - Research notes go to `.agents/work/<id>/research.md`.
  - A living spec is always the folder `specs/living/<capability>/`, with `SPEC.md` and, after a ship merges them, `data-model.md` and `contracts/`. This replaces the flat form of ADR 0008. A flat file `specs/living/<capability>.md` is a legacy item, and the migration moves it to `specs/living/<capability>/SPEC.md`. The other decisions of ADR 0008 stay: `specs/changes/active/`, the capability choice with the user's approval, the legacy check, and the migration on request.
  - The plan and its tasks stay under `.agents/work/`.
- **Alternatives:**
  - (b) The plan in the change folder, as in Spec Kit. A plan without a spec still needs `.agents/work/`, so plans get two locations. One work item is split across two folders, and the task-state writes of a run make `specs/` a work log.
  - (c) The flat file stays the default, and the ship step moves a capability into the folder form when it merges its first design file. No second migration is necessary, but two forms remain, and a ship can move a living spec.
  - (d) No `design.md`, and the PR body is the record. This is the cheapest option, but the record is outside the repository, and an agent does not read it in a later change.
- **Consequences:**
  - The living spec folder of a capability shows its current requirements, data model, and contracts in one place. Nothing fills it from the past: a data model or a contract that exists only in an archived change reaches the living folder when a later change alters it.
  - A change planned before this rule has no `design.md`. It merges no design file and ships as before.
  - office-harness and teknik-flow moved to flat living specs on 2026-12-20. They stop at the legacy check until they migrate again, and every relative link in a living spec then goes up one more level.
  - Each spec-linked plan writes one more file, and `/ac:implement` keeps it current when a decision changes.
  - Archived changes that hold `research.md` stay as they are. An active change that holds it keeps it.
