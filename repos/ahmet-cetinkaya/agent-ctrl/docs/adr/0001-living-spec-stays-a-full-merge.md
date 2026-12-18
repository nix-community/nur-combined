---
status: accepted
date: 2026-11-28
---

# 0001. The living spec stays a full merge, keyed by qualified IDs

- **Context:** The office-harness living spec grew to 1501 lines. It did not merge the changes; it appended them as per-change sections, with a hand-kept table of the requirements later changes modified. Three causes:
  - Requirement IDs had no rule across changes: each change numbers from `FR-001`.
  - The whole product was one capability.
  - The merge rule did not say where merged text goes.

  The owner wants the changes worked into the spec in the end.
- **Decision:**
  - Keep a full-merge living spec per narrow capability, organized by topic.
  - Every entry carries a permanent qualified ID `<NNNN>/FR-###`.
  - MODIFIED text replaces the old text in place, and `## History` is the only per-change list.
  - The ship step merges by ID, so a re-ship is idempotent.
  - A change that alters another unshipped change waits for it to ship.
- **Alternatives:**
  - (b) An index file that points at the archived change that holds the current text. It is cheaper to maintain, but it cannot be read as one document, and the owner wants the spec itself to hold the changes.
  - (c) No living file, as in Spec Kit. It is the cheapest option, but readers must follow `supersedes` chains by hand.
- **Consequences:**
  - Every ship edits the living spec, so narrow capabilities and the size rule stay important.
  - Qualified IDs make merges and re-ships deterministic.
  - Existing projects keep their layout until their owners tidy them; office-harness does this in ACF-229.
