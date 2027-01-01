# `whph-time-tracking` composition

- **Target and responsibility:** Write the user's own working time into WHPH up to now, on request or on a schedule, and help with their tasks and tags.
- **Sources:** None. Original skill from the owner's decisions of 2026-12-23: only his active chat time counts, and project tasks always have a tag; since 2026-12-27 nothing is recorded during a session, and the time is computed from the transcripts (`active-time.py`, tested by `test_active_time.py`), which keeps its own book of what it handed out and takes off what WHPH already holds.
- **Behavior taken:** A 10-minute gap rule over message timestamps, search before create, project tags with their parent tags, and the known traps of the WHPH tools.
- **Exclusions:** Agent run time, estimates, completion or edits of tasks without a request, and any use without a connected WHPH server.
