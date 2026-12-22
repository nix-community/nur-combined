---
status: superseded by 0009
date: 2026-12-20
---

# 0008. Living specs and in-flight changes get their own folders

- **Context:** The owner reported that living specs and change specs are easy to confuse.
  - In office-harness, `specs/` holds 36 capability folders beside `changes/`. 19 of them have the same name as an archived change, such as `specs/bulk-resume/` and `specs/changes/archive/0013-bulk-resume/`. From the folder list, a reader cannot tell the current behavior from the work.
  - The spec contract had to reserve `changes` as a capability name, because both kinds of folder share one level.
  - Every living spec folder holds only `SPEC.md`, so a folder adds a level and gives 36 editor tabs with the same name.
  - In-flight changes sit beside `archive/` and `parked/`, one level higher than shipped changes. The ship move therefore changes the depth of the change directory, and relative links from it break.
  - The first change that ships to a capability creates it, and nothing asks the user first. Most changes therefore created their own capability.
- **Decision:**
  - A living spec is the flat file `specs/living/<capability>.md`. It takes the folder form `specs/living/<capability>/SPEC.md` only when the user decides that the capability keeps a file beside its spec. A capability never has both forms.
  - In-flight changes (`draft`, `approved`, `in_progress`) live under `specs/changes/active/`. `archive/` and `parked/` stay.
  - `/ac:spec` shows the known capabilities. A new capability needs the user's approval.
  - A spec-driven project in the old layout stops at a legacy check. The migration runs only on the user's request, and it rewrites moved paths once, also in archived changes.
- **Alternatives:**
  - (b) A `specs/README.md` index, with the layout unchanged. It is cheap, but it explains the mix and does not remove it.
  - (c) The folder form for every capability. It adds a level for folders that hold nothing else.
  - (d) Commands that read both layouts. No project must migrate, but every lookup searches two places, permanently.
  - (e) Two top-level folders, as in OpenSpec (`openspec/specs/` and `openspec/changes/`). It needs a new root folder and a new spec-driven test, and gives nothing that `specs/living/` does not give.
- **Consequences:**
  - `specs/` has two children, `living/` and `changes/`, and `changes/` has three: `active/`, `archive/`, and `parked/`.
  - A change directory has the same depth in `active/`, `archive/`, and `parked/`, so relative links survive the ship, park, unpark, and reopen moves.
  - The flat living spec has the same depth as the old `specs/<capability>/SPEC.md`, so its relative links into `changes/archive/` and `changes/parked/` keep working after the migration. The migration rewrites every other affected link once, as its step 3 says.
  - Every existing spec-driven project stops at the legacy check until it migrates. The live apply of the catalog and the migration of office-harness and teknik-flow must happen together.
  - The migration, and a later move into the folder form, are the only edits allowed in a merged change. They change only paths.
