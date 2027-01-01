---
name: whph-time-tracking
description: Record the user's own working time in WHPH through its MCP tools, with tagged tasks. Use when the user, or a schedule they set up, asks to record time, or when they ask about tracked time, tasks, or tags; never during other work.
---

# WHPH Time Tracking

## Trigger

Use when the user asks to record time, when a run that the user scheduled asks for it, or when the user asks to add, track, or analyse tasks, time, or tags.

## Non-trigger

Record nothing during other work: no time, no task, no tag. Without a connected WHPH server, do nothing and say that nothing was recorded.

## What counts as time

- Only the time the user spends actively in the chat. Time the agent works on its own, however long, and time of parallel agents never counts.
- The gap between two messages of the user counts when it is 10 minutes or less, across all sessions, so no moment counts twice.
- A session that Office Harness started counts nothing, not even what the user typed in it: the office types into that terminal and the transcript cannot tell who wrote. `active-time.py` knows such a session by the office's status hook, or by its briefing in the system prompt or as the first message. This lasts until the office marks what it types.
- A sign can come late or never, so a session counts only once its transcript holds a system prompt snapshot and a finished turn with a Stop hook. Until then its messages count nothing and can only shorten a gap between counted messages, so their time does not move to another project. Time already booked stays booked when a sign appears later. A day he worked that shows nothing can mean that Claude Code no longer writes these, or that no Stop hook is configured.
- Only messages that the user typed count. `active-time.py` decides this and leaves out whatever is in doubt. Never estimate or correct its numbers by hand. In an office session a message counts by its text: one that opens like an office, harness or agent prompt (`AUTOMATIC_OPENINGS` in the script) does not; add a new automatic form there.

## Workflow

One run records everything up to now, today included, and shows today by project. A request in chat and a schedule use the same run. `$S` is `active-time.py` in this skill's folder; `map.json` and the script's book (`ledger.json`) live in `~/.local/state/whph/`. Add `--office-log <log.jsonl>` to every call where an agent office types into the sessions; without it its messages do not count.

0. First, `python3 $S --map ~/.local/state/whph/map.json`, without `--book` and `--pending`: it writes nothing. Each `<home>/@session/<id>` in `unmatched` is a session in the home folder with no task. Read what the user wrote in `~/.claude/projects/*/<id>.jsonl`, pick the task that fits the topic, or the user's fallback task, and add that path as a key in `map.json` before the next step. Nothing from the session goes into a task name or note.
1. `python3 $S --pending --map ~/.local/state/whph/map.json`. When `new` is false, say that nothing is new and stop, with no WHPH call; a `planned` count above 0 is told to the user.
2. Read from WHPH what it holds now, for every UTC day of the run (today and the 7 days before, never before the book's `start`), and write it to a held file `{"YYYY-MM-DD": {"<task_id>": seconds}}`, `{}` for an empty day. Take every task in `map.json` and write each one out for every day, `0` included: a task left out counts as 0 and its time is written again. If one read fails, stop and write nothing. A task that left `map.json` but has rows in the book stays in the held file under its own id, not under the folder's new task. Time on a task outside the map that recorded chat time goes under the task its folder maps to now. Then `python3 $S --book --map ~/.local/state/whph/map.json --held <file>`. The script takes off what WHPH has beyond its own writes, so a timer or another record is never added twice, refuses a missing day or an unknown task, enters each row in its book as planned and prints it. Only these rows may be written.
3. For each row, add exactly `write_seconds` to `task_id` with `occurredAt` at `occurred_at`. After each successful write, `python3 $S --confirm "<id>"`. A write that fails or gives no answer is not repeated and not confirmed. Never change a number, never add a row.
4. Report minutes per task and `days` for today, and list `new_folders` for the user to map. Never guess a task for a folder.

Rows in `left_planned` were handed out and never confirmed. The script does not hand them out again. Show them to the user with what WHPH holds for that day; `--confirm <id>` when it is there, `--drop <id>` only when the user saw that it is not and no other run is active.

The first run of a new book also needs `--since <day>`. `--limit 1` writes a single row to check before the rest. `--book` left out shows what a run would write.

A session that loaded an older rule may still record at each message. What it wrote before a run is taken off. What it writes after a run for minutes already written stays twice in WHPH, and the next run holds back that much of the same day and task, if that day gets more time.

`map.json` maps a folder to `{"project", "task", "task_id"}` or to `null` for never. A key covers the folders below it; `"=<folder>"` covers that folder only. Find the task and tag by project before creating one; a project task has a tag, with the parent tags its siblings have. Days and hours in the script are UTC, as WHPH sums them.

## Traps

- A timer the user runs in WHPH on a mapped task counts against the chat time of that day, so it is not added twice.
- There may be no delete tool. Check for a duplicate before creating a task or a tag, and never record a guess.
- Completing a task that has an estimated time and no time record can write the estimate as real time. Record the real time first, or leave the task open and say why.
- Records may be summed per hour or per day; do not promise exact start times.
- A failing tag list does not prove that a tag is missing. Look for it through the tags of tasks before creating it.

## Boundaries

Change only what the work needs: create tasks and tags, add time, set tags. Completing, renaming, or rescheduling a task, and any change to older records, need the user's request.
