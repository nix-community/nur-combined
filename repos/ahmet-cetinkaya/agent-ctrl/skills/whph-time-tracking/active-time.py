#!/usr/bin/env python3
"""Compute the user's active chat time from Claude Code transcripts.

Reads message times, session ids, folders, and what tells a typed message from an
automatic one. Never stores or prints message text. When in doubt, a message does not count.

Writing is guarded by a book of its own (ledger.json): every row is entered as planned
before it is handed out, and marked confirmed after the write. A row is only what the
computed time holds beyond the book, so nothing is ever handed out twice.
"""
import argparse
import collections
import contextlib
import datetime
import fcntl
import glob
import json
import os
import re
import sys

GAP_LIMIT = datetime.timedelta(minutes=10)
# An office types into the terminal, so in its sessions only the text tells who wrote.
# Everything the office, the harness or another agent sends has one of these openings.
AUTOMATIC_OPENINGS = ("You have new hive inbox", "You are ", "OFFICE TICK", "Hourly ops standup",
                      "This session is being continued", "Circuit breaker", "<", "[SYSTEM", "[Request",
                      "[office]")
# Test runs of an office write to their agents as a person would.
TEST_RUN_FOLDER = "/.hands-on"
# Office Harness types into the terminal too, and the transcript marks that text as written by a human. So no
# message of a session that it started counts. Either sign is enough: its status hook, or its briefing. A sign can
# come late or never, and written time cannot be taken back: a session counts only once its transcript holds a
# system prompt snapshot and the end of a turn with a Stop hook.
OFFICE_HARNESS_HOOK = re.compile(r"^http://127\.0\.0\.1:\d+/v1/hook/[0-9a-f-]{36}$")
OFFICE_HARNESS_BRIEFING = "in this office. Team: "
NO_FOLDER = ""
IGNORED = "ignored"
EXACT_MARK = "="
UTC = datetime.timezone.utc
NEW_FOLDER_SECONDS = 600
# Rounding leftovers under this are never written, so that a run settles at nothing left.
MIN_WRITE_SECONDS = 60
# A session in the home folder has no project of its own: it gets a folder per session to map by topic.
HOME, BY_SESSION = os.path.realpath(os.path.expanduser("~")), "@session"
STATE = os.path.expanduser("~/.local/state/whph")
LOOK_BACK_DAYS = 7


def parse_time(text):
    return datetime.datetime.fromisoformat(text.replace("Z", "+00:00")).astimezone()


def read_office_sessions(path):
    """Return the session ids an office log names, or None without a log."""
    if not path or not os.path.exists(path):
        return None
    sessions = set()
    with open(path, errors="replace") as lines:
        for line in lines:
            try:
                event = json.loads(line)
                if event.get("kind") == "session":
                    sessions.add(event["sessionId"])
            except (ValueError, KeyError):
                continue
    return sessions


def read_prompt(entry):
    """Return (opening text, origin kind, was queued) for a prompt entry, else None."""
    attachment = entry.get("attachment") or {}
    content = (entry.get("message") or {}).get("content")
    if entry.get("isSidechain") or entry.get("isMeta") or entry.get("isCompactSummary"):
        return None
    if entry.get("type") == "attachment" and attachment.get("type") == "queued_command":
        text, origin, queued = str(attachment.get("prompt", "")), attachment.get("origin"), True
    elif entry.get("type") == "user":
        if isinstance(content, list):
            if any(block.get("type") == "tool_result" for block in content):
                return None
            content = " ".join(block.get("text", "") for block in content)
        if not isinstance(content, str):
            return None
        text, origin, queued = content, entry.get("origin"), entry.get("promptSource") == "queued"
    else:
        return None
    kind = origin.get("kind") if isinstance(origin, dict) else origin
    return text[:40], kind, queued


def is_typed_by_user(entry, opening, kind):
    if kind == "human":
        return True
    # Desktop front ends send through the SDK and mark no origin.
    return kind is None and entry.get("entrypoint") == "t3-code" and not opening.startswith(("<", "["))


def is_office_harness_sign(entry):
    if any(OFFICE_HARNESS_HOOK.match(str(hook.get("command", ""))) for hook in entry.get("hookInfos") or []):
        return True
    attachment = entry.get("attachment") or {}
    return attachment.get("type") == "prompt_snapshot" and OFFICE_HARNESS_BRIEFING in json.dumps(attachment)


def session_folder(folder, session):
    return os.path.join(HOME, BY_SESSION, session) if os.path.realpath(folder) == HOME else folder


def session_messages(path, office_sessions):
    """Return [(time, folder)] of the messages the user typed in one transcript."""
    session = os.path.basename(path)[: -len(".jsonl")]
    prompts, is_office = [], session in (office_sessions or ())
    has_snapshot = has_ended_turn = False
    with open(path, errors="replace") as lines:
        for line in lines:
            try:
                entry = json.loads(line)
                if is_office_harness_sign(entry):
                    return []
                has_snapshot = has_snapshot or (entry.get("attachment") or {}).get("type") == "prompt_snapshot"
                has_ended_turn = has_ended_turn or entry.get("subtype") == "stop_hook_summary"
                prompt = read_prompt(entry)
                if prompt is None:
                    continue
                opening, kind, queued = prompt
                folder = entry.get("cwd", "")
                if not folder or TEST_RUN_FOLDER in folder:
                    continue
                is_office = is_office or ".munder-difflin" in folder or opening.startswith(AUTOMATIC_OPENINGS[0])
                prompts.append((parse_time(entry["timestamp"]), session_folder(folder, session), entry, opening, kind, queued))
            except (ValueError, KeyError, AttributeError):
                continue
    # Where the office types its briefing instead, it is the first message.
    first_typed = next((entry for _, _, entry, _, kind, _ in prompts if kind == "human"), None)
    if OFFICE_HARNESS_BRIEFING in json.dumps(first_typed):
        return []
    # An unproven session counts nothing but still shortens a gap, or its time would move to another folder.
    if not (has_snapshot and has_ended_turn):
        return [(time, NO_FOLDER) for time, _ in typed_messages(prompts, is_office, office_sessions)]
    return typed_messages(prompts, is_office, office_sessions)


def typed_messages(prompts, is_office, office_sessions):
    """Return [(time, folder)] of the prompts the user typed."""
    if not is_office:
        # A queued message carries its delivery time, not the typing time: left out.
        return [(time, folder) for time, folder, entry, opening, kind, queued in prompts
                if not queued and is_typed_by_user(entry, opening, kind)]
    if office_sessions is None:
        return []
    # The first prompt of an office session is the agent's assignment. Queued messages count here: the
    # user mostly writes to a busy agent, though such a message carries its delivery time, which can
    # be some minutes after the typing.
    return [(time, folder) for position, (time, folder, _, opening, kind, _) in enumerate(prompts)
            if kind == "human" and position > 0 and not opening.startswith(AUTOMATIC_OPENINGS)]


def active_seconds(messages, since, until):
    """Join all sessions into one line of time: {(UTC day, UTC hour, folder): seconds}."""
    ordered = sorted(messages)
    totals = collections.Counter()
    counted_at = None
    for (start, opening_folder), (end, folder) in zip(ordered, ordered[1:]):
        if opening_folder != NO_FOLDER:
            counted_at = start
        # An unproven stamp may only shorten a gap: the limit runs from the last proven message.
        if folder == NO_FOLDER or not counted_at or end - counted_at > GAP_LIMIT or not since <= start < until:
            continue
        moment, last = start.astimezone(UTC), end.astimezone(UTC)
        while moment < last:
            next_hour = moment.replace(minute=0, second=0, microsecond=0) + datetime.timedelta(hours=1)
            stop = min(next_hour, last)
            totals[(moment.date().isoformat(), moment.hour, folder)] += (stop - moment).total_seconds()
            moment = stop
    return totals


def match_folder(folder, mapping):
    """Return the target of the longest matching key, IGNORED for null, else None.

    A key covers a folder and everything below it; "=<folder>" covers that folder only.
    """
    real = os.path.realpath(folder)
    matches = {}
    for key, target in mapping.items():
        exact = key.startswith(EXACT_MARK)
        prefix = os.path.realpath(key[len(EXACT_MARK):] if exact else key)
        if real == prefix or (not exact and real.startswith(prefix.rstrip("/") + "/")):
            matches[(len(prefix), exact)] = target
    if not matches:
        return None
    return matches[max(matches)] or IGNORED


def computed_hours(totals, mapping):
    """Return ({"day hour": {(task_id, folder): seconds}}, targets, {(day, folder): seconds} unmatched)."""
    hours = collections.defaultdict(collections.Counter)
    targets, unmatched = {}, collections.Counter()
    for (day, hour, folder), seconds in totals.items():
        target = match_folder(folder, mapping)
        if target == IGNORED:
            continue
        if not target:
            unmatched[(day, folder)] += seconds
            continue
        targets[target["task_id"]] = target
        hours[f"{day}T{hour:02d}"][(target["task_id"], os.path.realpath(folder))] += seconds
    return hours, targets, unmatched


def unbooked_rows(hours, ledger):
    """Return rows per hour and task for what the computed time holds beyond the book.

    The book counts per hour and folder, so time once entered stays entered when the map changes.
    """
    booked, per_hour = collections.Counter(), collections.Counter()
    for entry in ledger["entries"]:
        for folder, seconds in entry["parts"].items():
            booked[(entry["hour"], folder)] += seconds
            per_hour[entry["hour"]] += seconds
    rows = []
    for hour in sorted(hours):
        # Never more than the hour still has free.
        free = int(sum(hours[hour].values())) - per_hour[hour]
        tasks = collections.defaultdict(dict)
        for (task_id, folder), seconds in sorted(hours[hour].items()):
            missing = int(seconds) - booked[(hour, folder)]
            if missing > 0:
                tasks[task_id][folder] = missing
        for task_id, missing_parts in sorted(tasks.items()):
            parts = {}
            for folder, missing in missing_parts.items():
                taken = min(missing, free - sum(parts.values()))
                if taken > 0:
                    parts[folder] = taken
            seconds = sum(parts.values())
            if seconds < MIN_WRITE_SECONDS:
                continue
            free -= seconds
            rows.append(dict(hour=hour, task_id=task_id, seconds=seconds, parts=parts, held={}))
    return rows


def take_held(rows, ledger, held):
    """Take off the rows what WHPH holds beyond the book.

    `held` is {UTC day: {task_id: seconds}} as WHPH has it now. Per day and task a run hands
    out the computed time minus the larger of that and the booked time, so a record from
    elsewhere (a timer, a session with an older rule) read before the run is not added again.
    """
    left = {day: collections.Counter(tasks) for day, tasks in held.items()}
    for entry in ledger["entries"]:
        left.get(entry["hour"][:10], collections.Counter())[entry["task_id"]] -= entry["seconds"]
    for row in rows:
        day = left.get(row["hour"][:10], collections.Counter())
        taken = min(row["seconds"], day[row["task_id"]])
        if taken > 0:
            row["held"][row["task_id"]] = taken
            day[row["task_id"]] -= taken
    return rows


def new_rows(hours, ledger, held):
    return take_held(unbooked_rows(hours, ledger), ledger, held)


def held_seconds(row):
    return sum(row["held"].values())


def present_rows(rows, targets):
    """Add the names and the moment that the write tool needs."""
    shown = []
    for row in rows:
        target = targets[row["task_id"]]
        moment = datetime.datetime.fromisoformat(f"{row['hour']}:00:00+00:00")
        shown.append(dict(hour=row["hour"], project=target["project"], task=target["task"], task_id=row["task_id"],
                          occurred_at=moment.astimezone().isoformat(), write_seconds=row["seconds"] - held_seconds(row)))
    return shown


def report(totals, mapping):
    """Return per-day seconds by project and the folders without a task."""
    days = collections.defaultdict(collections.Counter)
    for (day, _, folder), seconds in totals.items():
        target = match_folder(folder, mapping)
        if target != IGNORED:
            days[day][target["project"] if target else "?"] += seconds
    _, _, unmatched_days = computed_hours(totals, mapping)
    unmatched = collections.Counter()
    for (_, folder), seconds in unmatched_days.items():
        unmatched[folder] += seconds
    return {"days": {day: {name: round(s) for name, s in names.items()} for day, names in sorted(days.items())},
            "unmatched": {folder: round(s) for folder, s in unmatched.most_common() if round(s)},
            "new_folders": sorted({folder for (_, folder), s in unmatched_days.items() if s >= NEW_FOLDER_SECONDS})}


def read_json(path, default):
    if not path or not os.path.exists(path):
        return default
    with open(path) as handle:
        return json.load(handle)


def write_json(path, value):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    partial = f"{path}.{os.getpid()}"
    with open(partial, "w") as handle:
        json.dump(value, handle, indent=1)
        handle.flush()
        os.fsync(handle.fileno())
    os.replace(partial, path)


@contextlib.contextmanager
def book(state):
    """Hold the book for one change; a second run waits."""
    os.makedirs(state, exist_ok=True)
    path = os.path.join(state, "ledger.json")
    with open(path + ".guard", "w") as guard:
        fcntl.flock(guard, fcntl.LOCK_EX)
        ledger = read_json(path, {"start": None, "entries": []})
        yield ledger
        write_json(path, ledger)


def parse_options(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--projects", default=os.path.expanduser("~/.claude/projects"))
    parser.add_argument("--office-log", help="log.jsonl of an agent office; without it office messages never count")
    parser.add_argument("--state", default=STATE, help="folder of the book")
    parser.add_argument("--since", help="first UTC day; in a writing run only for a new book")
    parser.add_argument("--until", help="first UTC day left out, default: now; never in a writing run")
    parser.add_argument("--map", help='JSON {"<folder>" or "=<folder>": {project, task, task_id} or null}; prints the plan')
    parser.add_argument("--held", help="JSON {UTC day: {task_id: seconds in WHPH now}} of every day of the run, read just before it")
    parser.add_argument("--book", action="store_true", help="enter the rows as planned and hand them out for writing")
    parser.add_argument("--limit", type=int, help="hand out at most this many rows")
    parser.add_argument("--confirm", nargs="+", metavar="ID", help="mark written rows")
    parser.add_argument("--drop", nargs="+", metavar="ID", help="forget planned rows that the user saw are not in WHPH")
    parser.add_argument("--pending", action="store_true", help="tell whether there is time not yet handed out")
    return parser.parse_args(argv)


def utc_midnight(day):
    return datetime.datetime.fromisoformat(f"{day}T00:00:00+00:00")


def collect_totals(options, since, until):
    office_sessions = read_office_sessions(options.office_log)
    messages = [message
                for path in glob.glob(os.path.join(options.projects, "*", "*.jsonl"))
                if os.path.getmtime(path) >= since.timestamp()
                for message in session_messages(path, office_sessions)]
    return active_seconds(messages, since, until)


def mark(options):
    """Confirm or drop planned rows."""
    wanted = set(options.confirm or options.drop)
    with book(options.state) as ledger:
        planned = {entry["id"] for entry in ledger["entries"] if entry["state"] == "planned"}
        if wanted - planned:
            sys.exit(f"refused: not planned rows: {sorted(wanted - planned)}")
        if options.drop:
            ledger["entries"] = [entry for entry in ledger["entries"] if entry["id"] not in wanted]
        for entry in ledger["entries"]:
            if entry["id"] in wanted:
                entry["state"] = "confirmed"


def first_day(options, ledger_start, now):
    """A new book starts at --since; later runs look a few days back and never before it."""
    if not ledger_start:
        return options.since or str(now.date() - datetime.timedelta(days=LOOK_BACK_DAYS))
    return max(ledger_start, str(now.date() - datetime.timedelta(days=LOOK_BACK_DAYS)))


def check_held(held, since_day, today, mapping, ledger):
    """A day or a task left out would count as empty, so both refuse the run."""
    days = (today - datetime.date.fromisoformat(since_day)).days + 1
    wanted = [str(today - datetime.timedelta(days=back)) for back in range(days)]
    missing = sorted(day for day in wanted if not isinstance(held.get(day), dict))
    if missing:
        sys.exit(f"refused: --held needs {{task_id: seconds}} (or {{}}) for each of: {', '.join(missing)}")
    mapped = {target["task_id"] for target in mapping.values() if target}
    # A task that left the map keeps its own rows, so its time is named by its own id.
    booked = {entry["task_id"] for entry in ledger["entries"]}
    unknown = sorted({task_id for tasks in held.values() for task_id in tasks} - mapped - booked)
    if unknown:
        sys.exit(f"refused: --held names tasks outside --map, put their time under the mapped task: {', '.join(unknown)}")


def add_entry(ledger, row, state):
    row_id = f"{row['hour']} {row['task_id']} {ledger['next_id']}"
    ledger["next_id"] += 1
    ledger["entries"].append(dict(row, id=row_id, state=state))
    return row_id


def book_rows(options, mapping, now):
    """Enter the new rows as planned, then hand them out."""
    with book(options.state) as ledger:
        since_day = first_day(options, ledger["start"], now)
        totals = collect_totals(options, utc_midnight(since_day), now)
        hours, targets, _ = computed_hours(totals, mapping)
        held = read_json(options.held, {})
        check_held(held, since_day, now.date(), mapping, ledger)
        if not ledger["start"]:
            ledger.update(start=since_day, next_id=0)
        rows = new_rows(hours, ledger, held)
        open_rows = [entry for entry in ledger["entries"] if entry["state"] == "planned"]
        handed = []
        for row in rows:
            if row["seconds"] == held_seconds(row):
                add_entry(ledger, row, "confirmed")
            elif options.limit is None or len(handed) < options.limit:
                handed.append(row)
        shown = present_rows(handed, targets)
        for row, view in zip(handed, shown):
            view["id"] = add_entry(ledger, row, "planned")
    return {"writable": True, "rows": shown, "left_planned": open_rows, **report(totals, mapping)}


def main(argv=None):
    options = parse_options(argv)
    if options.confirm or options.drop:
        mark(options)
        return
    now = datetime.datetime.now(UTC)
    mapping = read_json(options.map, {})
    ledger = read_json(os.path.join(options.state, "ledger.json"), {"start": None, "entries": []})
    if options.book:
        if options.until or (options.since and ledger["start"]):
            sys.exit("refused: a writing run takes its span from the book")
        if not options.map:
            sys.exit("refused: --map is missing")
        if not (options.held and os.path.exists(options.held)):
            sys.exit("refused: a writing run needs --held, what WHPH has now per day and task")
        result = book_rows(options, mapping, now)
    else:
        since_day = options.since or first_day(options, ledger["start"], now)
        until = utc_midnight(options.until) if options.until else now
        totals = collect_totals(options, utc_midnight(since_day), until)
        hours, targets, _ = computed_hours(totals, mapping)
        rows = new_rows(hours, ledger, read_json(options.held, {}))
        if options.pending:
            result = {"new": any(row["seconds"] > held_seconds(row) for row in rows),
                      "planned": sum(entry["state"] == "planned" for entry in ledger["entries"])}
        elif options.map:
            result = {"writable": False, "rows": present_rows(rows, targets), **report(totals, mapping)}
        else:
            result = [dict(day=day, utc_hour=hour, folder=folder, minutes=round(seconds / 60, 1))
                      for (day, hour, folder), seconds in sorted(totals.items())]
    print(json.dumps(result, indent=1, ensure_ascii=False))


if __name__ == "__main__":
    main()
