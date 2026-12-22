---
name: ac:doc
description: "Write or update documentation for a function, module, API, feature, or flow from verified repository behavior."
argument-hint: "<target> [--type inline|reference|guide|architecture|explainer]"
---

# `/ac:doc` — Focused Documentation

Create documentation that is accurate for the current implementation, useful to a named audience, and placed where the repository already expects it.

## Usage

```
/ac:doc <target> [--type inline|reference|guide|architecture|explainer]
```

The [flags rule](../../skills/plan-execution/references/run-state.md#flags) applies: `--type` is optional, a sentence with its meaning has the same effect, and a `--name` that is addressed to this command and that it does not list is an error.

If the user asks to “explain” or “draft,” return documentation in chat; `--type explainer` is the exception, as the next paragraph says. If the user asks to “write,” “add,” or “update,” file edits are authorized within the resolved documentation scope.

For `--type explainer`, `<target>` may be a `<plan>` or a `<spec>`, named as the run-state reference's [Naming a plan](../../skills/plan-execution/references/run-state.md#naming-a-plan) and the spec contract's [Naming a spec](../../skills/work-planning/references/spec-contract.md#naming-a-spec) say. Without `--type explainer`, a one-word `<target>` that names no plan and no spec is an ordinary documentation target; with it, that is an error that lists the plans of the current branch. `--type explainer` is itself the request to write the explainer, and to show it as an artifact, which is not the publishing that Next Step and Boundaries reserve.

## Workflow

Activate `technical-writing`.

Run the [legacy check](../../skills/plan-execution/references/run-state.md#migrating-from-the-legacy-layout) before any plan or run-state access.

### 1. Resolve target and audience

Identify the exact function, module, API, feature, or flow; its intended reader; and the required form:

- **inline** — short why-comment or docstring for a non-obvious invariant or public contract;
- **reference** — signatures, inputs, outputs, errors, examples, compatibility;
- **guide** — task-oriented steps, prerequisites, verification, troubleshooting;
- **architecture** — responsibilities, boundaries, control/data flow, tradeoffs.
- **explainer** — a readable HTML view of a plan or spec under `.agents/` or `specs/`, for the user who must approve it. See step 6.

The reader and the form are inferred from the target and the request, and the Output states them. When the reader or the form cannot be inferred and the choice changes the document, the [flags rule](../../skills/plan-execution/references/run-state.md#flags) applies: the command asks, and in a run that cannot ask it writes a reference for a developer and says so.

### 2. Establish repository truth

Read the implementation, public interfaces, immediate callers, tests, configuration, and existing docs, with `explorer` only when finding them needs a broad search. Follow cross-references far enough to verify behavior and failure paths. Do not document names, guarantees, examples, or commands that were not verified.

### 3. Match local style and placement

Find neighboring docs, heading conventions, terminology, link style, generated-doc markers, and ownership. Prefer updating the canonical existing document over creating a parallel one. Never hand-edit generated, vendored, or external documentation. Write to the `technical-writing` skill: local style first, plain prose for the named reader where the repository has none.

### 4. Write only when authorized

Make requested edits yourself, in this session. Explain behavior at the reader's level, distinguish guarantees from examples, include error/failure behavior, and use runnable examples where the repository supports them. Public API, security, migration, or operational runbook changes receive an independent `advisor` review.

### 5. Verify

Check links, commands, code samples, formatting/lint rules, and consistency with the implementation. If a documentation toolchain exists, run its focused validation. Inspect the final diff for accidental behavior claims or unrelated rewrites.

### 6. Explainer for a plan or spec

The source plan or spec stays the only contract; approval is still given to the `.md` file. The explainer restates it for understanding and adds no requirement, task, or decision of its own.

- Open with one paragraph: what the plan does and why.
- Show task and phase order as a diagram: what runs first, what runs in parallel, what depends on what.
- For each decision, give the alternatives and the reason for the choice.
- Map the risks: what can break and which check proves it does not.
- Say what approval authorizes and what it does not.
- Cite the task, requirement, or decision ID for every claim. Put the source path and the date at the top, and state that the source file wins on any conflict.

This session writes the explainer itself and does not delegate it to a `worker`. Show it as an artifact when the runtime supports artifacts. Otherwise write `.agents/work/<slug>/plan.explain.html` (or `explain.html` next to the `SPEC.md` of a change or of a living spec) as one self-contained file. For an archived plan, or a spec under `specs/changes/archive/`, show the artifact or return the explainer in chat, and write no file: archived items are never edited. Check that the target is git-ignored before writing; if it is not, ask before writing it. Writing the explainer to a work item sets that item's `state.json` `updated_at`. Do not edit the source plan or spec.

## Output

State the documented target, audience, and form, changed files or chat draft, verified sources, validation run, and any behavior that could not be confirmed.

## Next Step

Close the turn by naming what follows the documentation, when anything does:

- Docs are part of a release → `/ac:changelog [range]`
- Docs revealed a behavior defect → `/ac:fix <symptom>`
- Docs are ready to ship with the branch → `/ac:verify`, then `/ac:pr`
- Nothing follows → say the documentation is complete and stop

Name at most one recommendation. Publishing remains a separate, authorized step.

Under the recommendation, add a `/goal` line as the [next-step reference](../../skills/plan-execution/references/next-step.md) defines, matching the recommendation, for example:

- `/ac:changelog` → `/goal every changelog target lists the notes for <range>`
- `/ac:fix` → `/goal <symptom> no longer reproduces and /ac:verify reports READY`
- `/ac:verify` → `/goal /ac:verify reports READY`

## Boundaries

- Comments explain **why**, hidden constraints, and surprising behavior — not what clear code already says.
- An explainer never changes, extends, or replaces its source plan or spec, and never changes its status.
- Do not invent future behavior, duplicate canonical docs, or change product code merely to make the docs easier to write.
- Do not publish docs, commit, or push without separate authorization.
