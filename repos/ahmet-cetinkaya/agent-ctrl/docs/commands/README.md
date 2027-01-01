# Command composition index

The only command namespace is `ac`, containing thirteen commands: `status`, `spec`, `plan`, `plan-review`, `implement`, `verify`, `review`, `fix`, `research`, `doc`, `changelog`, `pr`, and `pr-feedback`. Each record in this directory explains the legacy behavior retained, its skill-based composition, provider adaptation, exclusions, and attribution. These docs stay outside `commands/` because its scanner treats every Markdown file as a command.

## Command names and arguments

Follow these rules when you add or rename a command. [ADR 0006](../adr/0006-command-names-and-arguments.md) records why, and [ADR 0011](../adr/0011-a-reporting-command-is-named-for-what-it-reports.md) covers a command that only reports.

1. The prefix is `ac:`. It comes from the directory `commands/ac/`, not from a file name.
2. A name is one word. A command whose main output is one file is named for that file: `spec`, `plan`, `doc`, `changelog`, `pr`. A command that only reports and writes no file is named for what it reports: `status`. Any other command is a verb: `implement`, `verify`, `review`, `fix`, `research`.
3. A second word is allowed only as `<object>-<activity>`, so that the command sorts beside its base: `plan-review`, `pr-feedback`.
4. A variant is a flag, never a new command: `--checklist`, `--deep`, `--type`. A flag is an optional shortcut, and one concept has one flag name in all commands; [ADR 0007](../adr/0007-flags-are-optional-shortcuts.md) records the rule.
5. A temporary command starts with `_`.
6. A plan argument is written `<plan>`: a slug or a path. A spec argument is written `<spec>`: a path, a change number, or `<NNNN>-<slug>`. The run-state reference of the `plan-execution` skill defines how a plan is named and picked, and the spec contract of the `work-planning` skill defines how a spec is named.

The commands, in the order of the flow:

| Command | Purpose |
| --- | --- |
| `/ac:spec` | Write or refine one behavior spec. |
| `/ac:plan` | Write one decision-complete plan. |
| `/ac:plan-review` | Review a plan before it runs. |
| `/ac:implement` | Run an approved plan, or a clear scoped request. |
| `/ac:verify` | Give a readiness verdict from evidence. |
| `/ac:review` | Review code by area. |
| `/ac:pr` | Open a draft pull request. |
| `/ac:pr-feedback` | Address review feedback on the pull request. |
| `/ac:fix` | Diagnose and repair a defect. |
| `/ac:research` | Decide between adopt, extend, compose, and build. |
| `/ac:doc` | Write or update documentation. |
| `/ac:changelog` | Write release notes. |
| `/ac:status` | Report where the work stands, at any point of the flow. |

Records: [spec](spec.md), [plan](plan.md), [plan-review](plan-review.md), [implement](implement.md), [verify](verify.md), [review](review.md), [pr](pr.md), [pr-feedback](pr-feedback.md), [fix](fix.md), [research](research.md), [doc](doc.md), [changelog](changelog.md), [status](status.md).
