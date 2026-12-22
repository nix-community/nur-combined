# Design Artifacts

A plan derived from a spec writes its design beside the spec, where it is committed and archived with the change. The plan stays the execution contract and cites these files instead of copying them. A plan without a spec writes none of them; [architecture decision records](#architecture-decision-records) apply to every plan.

```text
specs/changes/active/<NNNN>-<slug>/
├── SPEC.md          # what and why (/ac:spec)
├── design.md        # approach, affected areas, change-local decisions (/ac:plan)
├── data-model.md    # entities this change adds or alters (/ac:plan)
└── contracts/       # interfaces this change adds or alters (/ac:plan)
```

`design.md` is a change record; `data-model.md` and `contracts/` are system description, merged into the living spec folder on ship (see [file kinds](spec-contract.md#file-kinds)). Every plan derived from a spec writes `design.md`. `data-model.md` and `contracts/` are written only when their condition holds; a missing file means the condition did not hold. Spec approval does not cover these files: they belong to the plan and are approved with it.

Research notes are not design artifacts. When planning researched an open question (an unknown, a dependency choice, or an integration pattern), the notes go to `.agents/work/<id>/research.md` beside the plan, and what was decided goes to `design.md` or an ADR. A `research.md` written before `design.md` existed stays in its change as a change record, and readers treat its entries as that change's design decisions.

## `design.md`

Every plan derived from a spec writes it, also for a `shape: small` spec, where it can be a few lines. A revision of a draft plan for a change without `design.md` writes it, and rewrites that change's `data-model.md` and `contracts/` into the forms below, with their `## Based on` lines, because from then on they merge on ship.

```markdown
## Approach

How the change is built: the path through the system, and why this path.

## Affected areas

- `<repository path>` — what changes there.

## Decisions

### DD-1 — <question>

- **Decision:** what was chosen.
- **Rationale:** why, tied to `FR-###`, `SC-###`, or a constraint.
- **Alternatives considered:** each option and why it lost.
- **Sources:** links or repository paths that support the decision (optional).

## Based on

- data-model.md#<Entity> — changed by <NNNN>
- contracts/<file> — sha256 <first 12 hex characters>

## Removed

- data-model.md#<Entity> — <reason>
- contracts/<file> — <reason>

## Shipped

- contracts/<file> — sha256 <first 12 hex characters>
```

- `## Decisions` holds the change-local decisions, one `DD-<n>` entry each. An ID is permanent and never reused. A decision that changes keeps its ID, gets the new text, and gets an entry under the spec's Deviations. `DD-` keeps these entries apart from the plan's own `D-<n>` decisions.
- `## Based on`, `## Removed`, and `## Shipped` appear only when the change adds, alters, or removes living design files. The spec contract's [Merging design files](spec-contract.md#merging-design-files) defines them: the session that copies or removes a living item writes `## Based on` and `## Removed` (`/ac:plan`, or `/ac:implement` in a reopen or an amendment), and the ship step writes `## Shipped`.

## `data-model.md`

Write when the spec's Key entities carry real structure (more than one entity, validation rules, or state transitions), or when the change alters an entity that the living `data-model.md` holds.

One `## <Entity>` section per entity, with the complete text of each entity that the change adds or alters; an existing entity starts from its living version. Per entity: its fields with meaning and constraints, identity and uniqueness, relationships, validation rules each traced to a `FR-###`, and state transitions (states, triggering events, guards). Describe types conceptually unless the plan has decided the storage. An entity that the change removes is listed in `design.md`, not here.

## `contracts/`

Write when the change adds or alters an interface that other systems or users consume: a public library API, a CLI, an HTTP or RPC endpoint, an event or message, a file format. Skip purely internal changes.

One file per interface, in the format natural for it — OpenAPI or JSON Schema for HTTP, a command synopsis with flags and exit codes for a CLI, type signatures for a library, a schema for events or files. The change's directory holds the complete new version of each interface that it adds or alters, started from the living file of the same name. Every operation traces to the `FR-###` it serves, and a breaking change says so explicitly. An interface that the change removes is listed in `design.md`, not here.

## Rules

- The plan's Context names each written artifact; tasks and acceptance criteria cite the decision, entity, or contract they implement. A spec-linked plan cites the `DD-<n>` entries of `design.md` for its technical decisions instead of repeating them, and keeps its execution decisions (delivery, commits, task order, defaults adopted for the owner) under its own Decisions.
- When implementation changes a design decision, the executing session updates the artifact and records the reason under the spec's Deviations, asking the user before a requirement-affecting change.
- The artifacts move to `archive/` with the change on ship, after the ship step merges `data-model.md` and `contracts/` into the living spec folder when the change has `design.md`. An archived change is never edited: a new change that alters an entity or a contract writes its own version, started from the living one.

## Architecture decision records

`/ac:plan` writes `docs/adr/<NNNN>-<slug>.md`, with or without a spec, when the plan makes a real design tradeoff: it weighed two or more viable options (in `design.md`, under the plan's Decisions, or with `advisor`), and the choice is hard to reverse or shapes code beyond this change, such as a module boundary, a data store, a protocol, a dependency, or a concurrency or security model. A choice local to this change goes to `design.md` for a spec-linked plan and stays under the plan's Decisions otherwise. Use the project's existing decision-record directory when it has one. `<NNNN>` is the next unused number there.

One decision per file, short enough to read in one screen:

```markdown
---
status: proposed # proposed | accepted | superseded by <NNNN>
date: <YYYY-MM-DD>
---

# <NNNN>. <decision>

- **Context:** the forces and constraints, citing `FR-###` when a spec is linked.
- **Decision:** what was chosen.
- **Alternatives:** each option and why it lost.
- **Consequences:** what gets easier, what gets harder, and what must stay true.
```

The plan's Decisions cite the ADR path. The ADR is `proposed` until the plan runs: `/ac:implement` sets the plan's cited `proposed` ADRs to `accepted` when it starts the approved plan, and a dropped draft plan deletes its `proposed` ADR. An accepted ADR is committed with the change and never rewritten: a reversal is a new ADR, and the old one's `status` becomes `superseded by <NNNN>`, its only allowed edit.
