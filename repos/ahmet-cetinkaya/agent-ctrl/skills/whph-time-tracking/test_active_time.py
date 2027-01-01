import concurrent.futures
import contextlib
import datetime
import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("active_time", os.path.join(os.path.dirname(__file__), "active-time.py"))
active_time = importlib.util.module_from_spec(spec)
sys.modules["active_time"] = active_time
spec.loader.exec_module(active_time)

SECRET = "PRIVATE-WORDS"
A = {"project": "A", "task": "Task one", "task_id": "t1"}
B = {"project": "B", "task": "Task two", "task_id": "t2"}
# Recent, so that a later run still looks back far enough to see it.
FIRST = datetime.datetime.now(datetime.timezone.utc).date() - datetime.timedelta(days=3)
DAY, NEXT_DAY, LATER_DAY = (str(FIRST + datetime.timedelta(days=n)) for n in (0, 1, 3))


def at(clock, day=DAY):
    return f"{day}T{clock}:00+00:00"


def typed(clock, folder="/code/a", text=SECRET, day=DAY, **extra):
    return {"type": "user", "timestamp": at(clock, day), "cwd": folder, "origin": {"kind": "human"},
            "message": {"content": text}, **extra}


# What every transcript of a session with a finished turn holds.
SNAPSHOT = {"type": "attachment", "attachment": {"type": "prompt_snapshot", "system": ["Plain."]}}
ENDED_TURN = {"type": "system", "subtype": "stop_hook_summary", "hookInfos": [{"command": "sh notify.sh"}]}


class ActiveTimeTest(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.TemporaryDirectory()
        self.addCleanup(self.root.cleanup)

    def path(self, name):
        return os.path.join(self.root.name, name)

    def write(self, name, entries, finished=(SNAPSHOT, ENDED_TURN)):
        if name.endswith(".jsonl"):
            entries = [*entries, *finished]
        os.makedirs(os.path.dirname(self.path(name)), exist_ok=True)
        with open(self.path(name), "w") as handle:
            handle.writelines(json.dumps(entry) + "\n" for entry in entries)
        return self.path(name)

    def call(self, *extra):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            active_time.main(["--projects", self.root.name, "--state", self.path("state"), *extra])
        self.assertNotIn(SECRET, output.getvalue())
        return json.loads(output.getvalue() or "null")

    def minutes(self, *extra):
        return sum(row["minutes"] for row in self.call("--since", DAY, "--until", NEXT_DAY, *extra))

    def map(self, mapping):
        return self.write("map.json", [mapping])

    def book(self, mapping, *extra, held=None, since=DAY):
        if not os.path.exists(self.path("state/ledger.json")):
            extra += ("--since", since)
        start = active_time.read_json(self.path("state/ledger.json"), {}).get("start") or since
        extra += ("--held", self.held(start, held or {}))
        return self.call("--book", "--map", self.map(mapping), *extra)

    def held(self, since, known):
        first, today = datetime.date.fromisoformat(since), datetime.datetime.now(datetime.timezone.utc).date()
        days = [str(first + datetime.timedelta(days=n)) for n in range((today - first).days + 1)]
        return self.write("held.json", [{day: known.get(day, {}) for day in days}])

    def confirm(self, result):
        if result["rows"]:
            self.call("--confirm", *[row["id"] for row in result["rows"]])

    def seconds(self, result):
        return sum(row["write_seconds"] for row in result["rows"])

    def entries(self):
        return active_time.read_json(self.path("state/ledger.json"), {})["entries"]

    def test_counts_gaps_up_to_ten_minutes(self):
        self.write("p/a.jsonl", [typed("10:00"), typed("10:10"), typed("10:21"), typed("10:25")])
        self.assertEqual(self.minutes(), 14)

    def test_parallel_sessions_are_not_counted_twice(self):
        self.write("p/a.jsonl", [typed("10:00"), typed("10:08")])
        self.write("q/b.jsonl", [typed("10:04", "/code/b"), typed("10:06", "/code/b")])
        self.assertEqual(self.minutes(), 8)

    def test_a_gap_is_cut_at_the_hour(self):
        self.write("p/a.jsonl", [typed("10:55"), typed("11:03")])
        self.assertEqual([(r["utc_hour"], r["minutes"]) for r in self.call("--since", DAY, "--until", NEXT_DAY)],
                         [(10, 5), (11, 3)])

    def test_automatic_messages_never_count(self):
        automatic = [
            typed("10:02", origin={"kind": "task-notification"}),
            typed("10:03", origin=None),
            typed("10:04", isMeta=True),
            typed("10:05", isCompactSummary=True),
            typed("10:06", origin={"kind": "peer"}),
            typed("10:07", origin=None, entrypoint="sdk-cli"),
            typed("10:07", promptSource="queued"),
        ]
        self.write("p/a.jsonl", [typed("10:00"), *automatic, typed("10:08")])
        self.assertEqual(self.minutes(), 8)

    def test_office_counts_the_users_text_and_no_automatic_form(self):
        folder = "/home/x/.munder-difflin/agent"
        self.write("p/s1.jsonl", [
            typed("09:00", folder, "You are an agent"),
            typed("10:00", folder),
            *[typed("10:03", folder, f"{opening} x") for opening in active_time.AUTOMATIC_OPENINGS],
            typed("10:05", folder, promptSource="queued"),
            typed("10:07", folder, origin={"kind": "peer"}),
            typed("10:08", folder),
        ])
        log = self.write("log.txt", [{"kind": "session", "sessionId": "s1", "agentId": "g"}])
        self.assertEqual(self.minutes("--office-log", log), 8)
        self.assertEqual(self.minutes(), 0)

    def test_a_session_of_office_harness_counts_nothing(self):
        hook = "http://127.0.0.1:4000/v1/hook/00000000-0000-0000-0000-000000000000"
        stopped = {"type": "system", "subtype": "stop_hook_summary", "hookInfos": [{"command": hook}]}
        briefed = {"type": "attachment", "attachment": {"type": "prompt_snapshot", "system": [
            "You are Ada, lead in this office. Team: Core. Project: p."]}}
        messages = [typed("10:00"), typed("10:05")]
        for sign in (stopped, briefed):
            self.write("p/a.jsonl", [*messages, sign])
            self.assertEqual(self.minutes(), 0)

    def test_other_hooks_and_quoted_text_do_not_exclude_a_session(self):
        others = {"type": "system", "subtype": "stop_hook_summary", "hookInfos": [
            {"command": "http://127.0.0.1:4000/hook/an-agent"}, {"command": "sh notify.sh"}]}
        quoted = typed("10:03", text="You are Ada, lead in this office. Team: Core.")
        self.write("p/a.jsonl", [typed("10:00"), quoted, others, typed("10:05")])
        self.assertEqual(self.minutes(), 5)

    def test_a_session_counts_only_with_a_snapshot_and_an_ended_turn(self):
        messages = [typed("10:00"), typed("10:05")]
        for finished in ((), (SNAPSHOT,), (ENDED_TURN,)):
            self.write("p/a.jsonl", messages, finished)
            self.assertEqual(self.minutes(), 0)
        self.write("p/a.jsonl", messages)
        self.assertEqual(self.minutes(), 5)

    def test_an_unproven_session_moves_no_time_to_another_folder(self):
        self.write("p/a.jsonl", [typed("10:00"), typed("10:08")])
        self.write("q/b.jsonl", [typed("10:05", "/code/b")], ())
        self.assertEqual(self.minutes(), 3)

    def test_an_unproven_session_never_splits_a_long_gap_into_counted_ones(self):
        self.write("p/a.jsonl", [typed("10:00"), typed("10:18")])
        self.write("q/b.jsonl", [typed("10:09", "/code/b")], ())
        self.assertEqual(self.minutes(), 0)

    def test_a_briefing_as_the_first_message_excludes_the_session(self):
        briefing = typed("10:00", text="You are Ada, lead in this office. Team: Core. Project: p.")
        self.write("p/a.jsonl", [briefing, typed("10:05")])
        self.assertEqual(self.minutes(), 0)

    def test_test_runs_of_an_office_never_count(self):
        folder = "/home/x/.munder-difflin/worktrees/w/.hands-on/ceo"
        self.write("p/s1.jsonl", [typed("09:00", folder, "Boss"), typed("10:00", folder), typed("10:05", folder)])
        self.assertEqual(self.minutes("--office-log", self.write("log.txt", [])), 0)

    def test_a_home_folder_session_is_mapped_by_its_own_id(self):
        home, folder = active_time.HOME, f"{active_time.HOME}/{active_time.BY_SESSION}/a"
        self.write("p/a.jsonl", [typed("10:00", home), typed("10:05", home)])
        mapping = {f"={home}": None}
        look = self.call("--since", DAY, "--until", NEXT_DAY, "--map", self.map(mapping))
        self.assertEqual((look["rows"], look["unmatched"]), ([], {folder: 300}))
        look = self.call("--since", DAY, "--until", NEXT_DAY, "--map", self.map({**mapping, folder: A}))
        self.assertEqual(self.seconds(look), 300)

    def setup_day(self, *clocks, folder="/code/a"):
        self.write("p/a.jsonl", [typed(clock, folder) for clock in clocks])

    def test_a_second_run_writes_nothing_and_a_later_one_only_what_is_new(self):
        mapping = {"/code/a": A, "/code/b": B}
        self.setup_day("10:00", "10:10")
        first = self.book(mapping)
        self.assertEqual(self.seconds(first), 600)
        self.confirm(first)
        self.assertEqual(self.seconds(self.book(mapping)), 0)
        self.write("p/a.jsonl", [typed("10:00"), typed("10:10"), typed("10:20", "/code/b"),
                                 typed("10:58"), typed("11:06")])
        second = self.book(mapping)
        self.assertEqual([(r["task_id"], r["hour"][11:], r["write_seconds"]) for r in second["rows"]],
                         [("t1", "10", 120), ("t2", "10", 600), ("t1", "11", 360)])
        self.confirm(second)
        self.assertEqual(self.seconds(self.book(mapping)), 0)

    def test_a_planned_row_that_was_not_confirmed_is_never_handed_out_again(self):
        self.setup_day("10:00", "10:10")
        first = self.book({"/code/a": A})
        again = self.book({"/code/a": A})
        self.assertEqual((again["rows"], [e["id"] for e in again["left_planned"]]), ([], [first["rows"][0]["id"]]))
        with self.assertRaises(SystemExit):
            self.call("--confirm", "unknown")
        self.call("--drop", first["rows"][0]["id"])
        self.assertEqual(self.seconds(self.book({"/code/a": A})), 600)

    def test_another_mapping_does_not_write_the_same_hour_again(self):
        self.setup_day("10:00", "10:10")
        self.confirm(self.book({"/code/a": A}))
        self.assertEqual(self.book({"/code/a": B})["rows"], [])

    def test_what_whph_held_before_the_book_is_taken_off_once(self):
        self.setup_day("10:00", "10:10", "11:00", "11:10")
        first = self.book({"/code/a": A}, held={DAY: {"t1": 700}})
        self.assertEqual([r["write_seconds"] for r in first["rows"]], [500])
        self.confirm(first)
        self.assertEqual(self.book({"/code/a": A})["rows"], [])
        self.setup_day("10:00", "10:10", "11:00", "11:10", "12:00", "12:10")
        self.assertEqual(self.seconds(self.book({"/code/a": A})), 600)

    def test_held_time_comes_off_its_own_task_first(self):
        self.write("p/a.jsonl", [typed("10:00"), typed("10:10"), typed("11:00", "/code/b"), typed("11:10", "/code/b")])
        result = self.book({"/code/a": A, "/code/b": B}, held={DAY: {"t2": 600}})
        self.assertEqual([(r["task_id"], r["write_seconds"]) for r in result["rows"]], [("t1", 600)])

    def test_a_record_from_elsewhere_after_the_first_run_is_not_added_again(self):
        self.setup_day("10:00", "10:10")
        self.confirm(self.book({"/code/a": A}))
        self.setup_day("10:00", "10:10", "11:00", "11:10")
        # WHPH now has our 600 s and 450 s from a timer or an old session.
        later = self.book({"/code/a": A}, held={DAY: {"t1": 1050}})
        self.assertEqual(self.seconds(later), 150)
        self.confirm(later)
        self.assertEqual(self.book({"/code/a": A}, held={DAY: {"t1": 1200}})["rows"], [])

    def test_a_record_written_after_a_run_is_held_back_by_the_next_one(self):
        self.setup_day("10:00", "10:10")
        self.confirm(self.book({"/code/a": A}))
        # An old session added the same 600 s afterwards: WHPH is ahead by that much.
        self.setup_day("10:00", "10:10", "11:00", "11:10", "12:00", "12:05")
        later = self.book({"/code/a": A}, held={DAY: {"t1": 1200}})
        self.assertEqual(self.seconds(later), 300)

    def test_a_planned_row_counts_as_booked_whether_or_not_whph_has_it(self):
        for held in ({}, {DAY: {"t1": 600}}):
            with self.subTest(held=held):
                self.setup_day("10:00", "10:10")
                self.book({"/code/a": A})
                self.setup_day("10:00", "10:10", "11:00", "11:10")
                self.assertEqual(self.seconds(self.book({"/code/a": A}, held=held)), 600)
                os.remove(self.path("state/ledger.json"))

    def test_a_task_that_left_the_map_is_still_named_by_its_own_id(self):
        self.setup_day("10:00", "10:10")
        self.confirm(self.book({"/code/a": A}))
        self.setup_day("10:00", "10:10", "11:00", "11:10")
        later = self.book({"/code/a": B}, held={DAY: {"t1": 600}})
        self.assertEqual([(r["task_id"], r["write_seconds"]) for r in later["rows"]], [("t2", 600)])

    def test_a_held_task_outside_the_map_refuses(self):
        self.setup_day("10:00", "10:10")
        with self.assertRaises(SystemExit):
            self.book({"/code/a": A}, held={DAY: {"other": 200}})

    def test_a_new_book_refuses_a_day_left_out_of_held(self):
        self.setup_day("10:00", "10:10")
        with self.assertRaises(SystemExit):
            self.call("--book", "--since", DAY, "--held", self.write("part.json", [{DAY: {}}]),
                      "--map", self.map({"/code/a": A}))
        self.assertFalse(os.path.exists(self.path("state/ledger.json")))

    def test_a_row_id_is_never_used_twice(self):
        mapping = {"/code/a": A, "/code/b": B}
        self.write("p/a.jsonl", [typed("10:00"), typed("10:05"), typed("10:10", "/code/b")])
        first = self.book(mapping)
        dropped, kept = first["rows"][1]["id"], first["rows"][0]["id"]
        self.call("--confirm", kept)
        self.call("--drop", dropped)
        self.assertNotIn(self.book(mapping)["rows"][0]["id"], (dropped, kept))
        with self.assertRaises(SystemExit):
            self.call("--drop", kept)

    def test_a_changed_map_never_moves_time_already_written(self):
        self.write("p/a.jsonl", [typed("10:00"), typed("10:10"), typed("10:15", "/code/c")])
        self.confirm(self.book({"/code/a": A}))
        later = self.book({"/code/a": B, "/code/c": {"project": "C", "task": "Task three", "task_id": "t3"}})
        self.assertEqual([(r["task_id"], r["write_seconds"]) for r in later["rows"]], [("t3", 300)])

    def test_one_row_first_then_the_rest(self):
        self.setup_day("10:00", "10:10", "11:00", "11:10")
        first = self.book({"/code/a": A}, "--limit", "1")
        self.confirm(first)
        second = self.book({"/code/a": A})
        self.assertEqual((self.seconds(first), self.seconds(second)), (600, 600))

    def test_runs_at_the_same_moment_hand_out_a_row_once(self):
        self.setup_day("10:00", "10:10")
        def reserve(_):
            with active_time.book(self.path("state")) as ledger:
                rows = active_time.new_rows({f"{DAY}T10": {("t1", "/code/a"): 600}}, ledger, {})
                ledger.setdefault("next_id", 0)
                for row in rows:
                    active_time.add_entry(ledger, row, "planned")
                return len(rows)
        with concurrent.futures.ThreadPoolExecutor(8) as pool:
            self.assertEqual(sum(pool.map(reserve, range(24))), 1)

    def test_a_writing_run_needs_the_held_time_once_and_takes_no_span(self):
        self.setup_day("10:00", "10:10")
        with self.assertRaises(SystemExit):
            self.call("--book", "--map", self.map({"/code/a": A}))
        self.book({"/code/a": A})
        for span in (("--since", DAY), ("--until", DAY)):
            with self.assertRaises(SystemExit):
                self.book({"/code/a": A}, *span)

    def test_a_look_without_book_writes_nothing(self):
        self.setup_day("10:00", "10:10")
        look = self.call("--since", DAY, "--until", NEXT_DAY, "--map", self.map({"/code/a": A}))
        self.assertEqual((look["writable"], self.seconds(look)), (False, 600))
        self.assertFalse(os.path.exists(self.path("state/ledger.json")))

    def test_ignored_and_exact_folders_and_every_day_of_a_new_folder(self):
        self.write("p/a.jsonl", [typed("10:00", "/home/x"), typed("10:05", "/home/x"),
                                 typed("10:10", "/home/x/new"), typed("10:20", "/home/x/new")])
        result = self.call("--since", DAY, "--until", LATER_DAY, "--map", self.map({"=/home/x": None}))
        self.assertEqual((result["rows"], result["new_folders"], result["unmatched"]),
                         ([], ["/home/x/new"], {"/home/x/new": 900}))


if __name__ == "__main__":
    unittest.main()
