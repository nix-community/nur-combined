---
status: accepted
date: 2026-12-17
---

# 0007. A flag of an `ac` command is an optional shortcut

- **Context:** ADR 0006 made a variant a flag, never a new command. It did not say when a flag is needed or how many names a concept gets.
  - Six commands had nine flag names. Two of them, `--diagnose-only` of `/ac:fix` and `--plan-only` of `/ac:pr-feedback`, meant the same: stop before the first edit.
  - `--with-review` of `/ac:fix` asked for a review that the command already runs when the fix touches risky logic. `--audience` of `/ac:doc` gave a value that the command already infers.
  - A flag was not visible while the user typed the command, so each one had to be remembered. Only `/ac:review` asked for a choice that the user did not give.
- **Decision:**
  - Every flag is optional. Without it, the command infers the choice from the argument and the request and says what it chose. When it cannot infer a choice that changes the outcome, it asks one question through the question tool of the runtime; when the runtime cannot ask, it takes its default and says so.
  - One concept has one flag name in all commands. `--plan-only` stops `/ac:fix` and `/ac:pr-feedback` before the first edit.
  - A flag exists only for a choice that the command cannot infer and that is worth a shortcut. `--with-review` and `--audience` are removed. Six names stay: `--plan-only`, `--deep`, `--area`, `--type`, `--capability`, `--checklist`.
  - The meaning of a flag, written as a sentence in the argument, has the effect of the flag. A bare word is never a flag.
  - A flag that is addressed to the command and that the command does not list is an error; the command lists its flags and does nothing. A removed name gets no alias.
  - The `argument-hint` of a command shows its arguments and flags while the user types, and repeats its Usage block.
- **Alternatives:**
  - (b) A bare word as a flag (`/ac:plan-review deep`). A one-word argument already names a plan, and an argument that names none is an error that lists the plans; a second meaning for one word needs a precedence rule.
  - (c) A command for each variant, such as `/ac:diagnose`. ADR 0006 rejects it, and more names are harder to remember than fewer flags.
  - (d) Keep the removed names as aliases. An alias keeps the second name alive, and the catalog has one user.
  - (e) Ignore an unknown flag. `/ac:fix <issue> --diagnose-only` would then edit files, although the user asked the command not to.
  - (f) No flags, only sentences. A flag is exact and short, and the Next Step lines of the commands cite flags.
- **Consequences:**
  - `/ac:fix <issue> --diagnose-only`, `/ac:fix <issue> --with-review`, and `/ac:doc <target> --audience <reader>` now end in the error for an unknown flag.
  - `/ac:plan-review` asks for the depth of the review before the first round when the plan crosses a risk boundary and no depth was given.
  - A new flag needs a reason under this rule: the command cannot infer the choice, and no existing name has the meaning.
  - A text of the user that holds `--word` as part of an issue, a request, or a target is not a flag; the command must tell the two apart.
