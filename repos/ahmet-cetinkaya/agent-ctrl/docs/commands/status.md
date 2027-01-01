# `/ac:status` composition

- **Target and responsibility:** A read-only report of where each piece of work stands: stage, who acts next, and the next step.
- **Sources:** [AI Native Engineering Workspace](https://github.com/engindemirog/ai-native-engineering-workspace) `docs/commands.md`, the `scripts/status` entry: a stage derived from the files, with who acts next and the next step.
- **Behavior taken:** Stage computed from spec, plan, ledger, and verify reports, never from a remembered value, and one row per piece of work.
- **Composition:** The stage table lives in the run-state reference of `plan-execution`, so the commands that write `state.json` and the command that reads it use one rule.
- **Provider adaptation:** Markdown rules that the agent follows, with no script and no provider tool.
- **Exclusions:** A status script, its JSON output, progress percentages, time estimates, merge checks over the network, and repairs of what the report finds.
- **Attribution:** Original rewrite drawing on [AI Native Engineering Workspace](https://github.com/engindemirog/ai-native-engineering-workspace) (MIT); no upstream prose is copied verbatim.
