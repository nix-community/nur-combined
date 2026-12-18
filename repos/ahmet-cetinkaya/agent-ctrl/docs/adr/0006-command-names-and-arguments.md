---
status: accepted
date: 2026-12-16
---

# 0006. One naming rule for the `ac` commands, and one way to name a plan or a spec

- **Context:** The twelve `/ac:*` commands grew one at a time, and no rule says how a command is named or how it takes a plan or a spec.
  - Two names read wrong. `/ac:run` does not say what it runs, and Claude Code has its own `/run` skill with another meaning (start the application). `/ac:pr-address` also reads as "the address of a PR".
  - The same plan is `[plan-slug]` in one command, `<plan-path>` in another, and `<scope>` in a third. Only one command picks the plan when none is given. A spec is always a path, although every change has a number.
  - A comparison of eight reference projects on 2026-12-16 showed the options: spec-kit (`/speckit.plan`, verbs, one command per variant), AI Native Engineering Workspace (`/plan`, `/build`, no prefix), Compound Engineering (`/ce-plan`; it left `ce:` because its unprefixed names collided with other plugins and because the colon was in its file names), SuperClaude (`/sc:implement`, prefix from a directory, variants as flags), and Everything Claude Code (99 flat commands, one per language).
- **Decision:**
  - The prefix stays `ac:`. It comes from the directory `commands/ac/`, not from a file name.
  - A command name is one word. A command whose main output is one file is named for that file (`spec`, `plan`, `doc`, `changelog`, `pr`); any other command is a verb (`implement`, `fix`, `research`, `review`, `verify`).
  - A second word is allowed only as `<object>-<activity>`, so that the command sorts beside its base: `plan-review`, `pr-feedback`.
  - A variant is a flag, never a new command. A temporary command starts with `_`.
  - `/ac:run` becomes `/ac:implement`, and `/ac:pr-address` becomes `/ac:pr-feedback`. The old names get no alias.
  - A plan argument is written `<plan>` and is a slug or a path. A spec argument is written `<spec>` and is a path, a change number, or `<NNNN>-<slug>`.
  - `/ac:implement`, `/ac:verify`, and `/ac:plan-review` pick the plan in the same way when none is given: the plan of the current branch, when exactly one is eligible. A run that picked a plan is scoped to that plan.
- **Alternatives:**
  - (b) A hyphen prefix (`/ac-plan`), as Compound Engineering chose. Its two reasons do not hold here: the prefix exists already, and it is not in a file name.
  - (c) No prefix (`/plan`, `/verify`), as ANEW does. The names collide with built-in commands and with other plugins.
  - (d) Keep `/ac:run`. It is the most-typed name after `/ac:verify`, but it stays ambiguous beside `/run`.
  - (e) Aliases for the old names. An alias is a second command file that must render and stay in step, and the catalog has one user.
- **Consequences:**
  - The two names change in every command, skill, agent, document, and eval file that cites them.
  - ADRs 0001 to 0005 and this ADR keep the old names: an accepted ADR is never rewritten. This ADR is the map from the old names to the new ones.
  - A plain `agent-ctrl apply` does not remove a command that left the catalog, so the first live apply after this change needs `--override`, or the two old files are removed by hand.
  - A session that started before the live apply still has the old names.
  - `/ac:verify` without an argument now means "verify this branch": on a branch with exactly one eligible plan it verifies that plan. This changes one consequence of ADR 0005, which says that a run without the plan as its scope writes no verification summary: a run that picked the plan now writes or removes the summary like `/ac:verify <plan>`.
  - A verification of the working state without the plan needs an explicit scope, for example a path. `/ac:pr` passes one when it runs the gate itself.
  - Plans and reports under `.agents/` that were written before the change keep the old names; they are history.
