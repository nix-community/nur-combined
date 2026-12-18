---
name: game-design-docs
description: Reference templates, genre notes and code-quality checklists for game design documents and Godot C# code. Use when drafting a game design document, game pillars, an economy model, a systems index, an architecture decision record, a sprint or test plan, or when you design a farming, co-op or factory-automation game, or review gameplay, network or data-file code. Not for the document workflow itself (`game-docs`), nor for running a studio process.
---

# Game Design Docs

Read-only reference content. Open only the file the task needs. Fill a template in place; do not copy its sections unchanged into the project.

## Source

The files come unchanged from [Donchitos/Claude-Code-Game-Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) at commit `abc0de79d6ceb0b5d7aa693945849b3937afbe6a` (v1.3.0, MIT; see `LICENSE`). Only content was taken. The upstream hooks, settings, agents and orchestration skills are not part of this skill.

## Use these files as reference only

The upstream studio process is not installed here. Treat these items in the files as examples, not as instructions:

- slash commands such as `/sprint-plan` or `/qa-plan`, and the `production/` folder layout;
- the "Collaboration Protocol" and any "May I write this to ...?" approval step;
- the `paths:` and `tools:` lines at the top of a file.
- named studio roles and approvers (for example a creative director or a sign-off), the hand-offs to other agents, and studio paths such as `docs/engine-reference` or `technical-preferences.md`. They are examples only. The user holds every approval, and a missing studio file is not a reason to create one.

Follow the instructions of the current project and of the user first.

## Templates (`references/templates/`)

| File | Use for |
| --- | --- |
| `game-pillars.md` | Define the core fantasy, the design pillars and the anti-pillars. |
| `game-design-document.md` | Outline the design document of one system. |
| `systems-index.md` | List every system, its dependencies and its design order. |
| `economy-model.md` | Model currencies, sources, sinks and balance targets of one system. |
| `architecture-decision-record.md` | Record one technical decision. |
| `sprint-plan.md` | Plan one sprint. |
| `test-plan.md` | Plan the QA of one sprint or feature. |

## Genre notes (`references/genres/`)

`farming-life-sim.md`, `co-op.md` and `factory-automation.md` list the systems, camera, online and balance questions of each genre. Read the file for each genre the game combines.

## Code checklists

- `references/checklists/godot-csharp-specialist.md`: Godot 4 C# quality points (attribute exports, signal delegates, async, type-safe node access). Use the quality sections as a review checklist. Skip its "Collaboration Protocol", and do not act as the agent it describes.
- `references/rules/`: `gameplay-code.md`, `network-code.md`, `test-standards.md` and `data-files.md`. Each one is a short rule set for one kind of code. Apply it as a review checklist when you write or review that code. It is not enforced automatically.
