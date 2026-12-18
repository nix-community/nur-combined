# `shell` composition

- **Target and responsibility:** One thin universal rule that stops agent shell calls from hanging on stdin.
- **Sources:** None. Original rule, from the 2026-12-17 incident where a bare `ls` (aliased to `eza --icons=auto --hyperlink=auto` in the owner's shell snapshot) read stdin forever and left stuck processes.
- **Behavior taken:** Always pass a path to `ls` or use `command ls`; add `</dev/null` to other commands that may read stdin.
- **Exclusions:** The owner's alias is not changed here; the rule works around it for every agent.
