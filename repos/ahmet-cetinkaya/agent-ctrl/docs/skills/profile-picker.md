# profile-picker

- **Target and responsibility:** Match the current project to profiles in the agent-ctrl catalog and report the `agent-ctrl profile apply` line.
- **Sources:** None. Original skill. The role is the same as the Anthropic `claude-code-setup` recommender, narrowed to the local catalog.
- **Behavior:** Inventory, read the catalog, match by layer, check env variables and conflicts, report gaps.
- **Exclusions:** Applying profiles, installing anything from outside the catalog, reading `.env` files.
- **Hand-off:** Gaps go to `claude-automation-recommender`.
