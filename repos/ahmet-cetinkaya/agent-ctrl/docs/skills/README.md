# Skill composition index

Fifteen skills ship. Eight are composed from source material: `work-planning`, `plan-execution`, `systematic-debugging`, `solution-research`, `risk-review`, `readiness-verification`, `secure-engineering`, and `git-workflow`. The ninth, `technical-writing`, is original. The tenth, `agent-browser`, wraps the agent-browser CLI for ordinary browser needs and merges no source material. The eleventh, `skill-creator`, is an upstream copy (anthropics/skills) for creating and benchmarking skills; its scripts are kept whole because they orchestrate each other. The twelfth, `omniroute-image`, wraps the OmniRoute images endpoint in one script with a model fallback chain and merges no source material. Each record names exact source paths and sections, then documents merge, adaptation, exclusions, and attribution. The thirteenth, `claude-automation-recommender`, is an upstream copy (anthropics/claude-plugins-official, Apache-2.0). The fourteenth, `profile-picker`, is original and recommends agent-ctrl profiles for a project. The fifteenth, `whph-time-tracking`, is original and records the user's working time in WHPH. The executable skill scanner loads only `skills/*/SKILL.md`.

## Where each skill comes from

`scripts/skill-upstreams/sources.json` is the one record a script can read: one line for each skill of the catalog and of the profiles, and for each agent and command of a profile. The rules of the profiles, and the agents and commands at the catalog root, are not in it. The records in this directory, the `UPSTREAM.md` files and the license files stay as they are, for people; an entry names its record.

| Origin | Meaning |
|---|---|
| `copy` | Copied from one upstream commit. The commit was found by comparing the whole folder at import with the history of the source, or it was written down at import and confirmed the same way. A `note` says where the match is weaker |
| `composed` | Rewritten here from several sources, named in its record |
| `own` | Written for this catalog |
| `unknown` | The origin could not be proven. Never fill it with a guess |

`.agent-ctrl-source.json` is a different file: the agent-ctrl CLI writes it into a skill that it installs from the registry. Leave it alone; the scripts do not use it.

```bash
bun scripts/skill-upstreams/cli.js check                        # what changed upstream, which own facts are old
bun scripts/skill-upstreams/cli.js update <skill> [--to <tag>]  # merge into .local/skill-upstreams, write the diffs
bun scripts/skill-upstreams/cli.js review <skill>               # again, after an edit in merged/
bun scripts/skill-upstreams/cli.js apply <skill> --digest <digest> --reviewed-by <name>
bun test scripts/skill-upstreams
```

`check` needs the network and ends with 1 when a source fails or a skill has no entry. `update` keeps local changes and stops at a conflict. It refuses a file that git ignores here, and names such as `.gitattributes`, `CLAUDE.md` or a name with invisible characters: import those by hand. `apply` takes only the state that was reviewed; it does not commit and does not touch the live copies. A new skill, profile agent or profile command needs an entry in the same change: a test fails without it.

A file written here can carry a line `Facts checked: YYYY-MM-DD`; `check` reports it when the date is older than 6 months.
