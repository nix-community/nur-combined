---
status: accepted
date: 2026-12-23
---

# 0011. A command that only reports is named for what it reports

- **Context:** ADR 0006 names a command for the file it writes, and otherwise with a verb. `/ac:status` writes no file, and its name is a noun.
- **Decision:** A command that only reports and writes no file is named for what it reports: `status`. The rest of ADR 0006 stays.
- **Alternatives:**
  - A verb such as `/ac:report` or `/ac:show`. Neither says what it reports without an argument.
- **Consequences:** `docs/commands/README.md` holds the full naming rules, this one included.
