import subprocess
import unittest

from .engine import apply, merge, refresh, select
from .syntax import Refuse, parse, port
from .watch import aur_metadata, delta


class Engine(unittest.TestCase):
    def test_whitespace_and_offset(self):
        a = {"x": "first\nsecond line\nthird\nfourth\nlast\n"}
        b = {"x": a["x"].replace("third", "edited")}
        c = {"x": "prelude\n" + a["x"].replace("second line", "second  line")}
        result = apply(c, refresh(a, b), relax=True)
        self.assertEqual(result["x"], c["x"].replace("third", "edited"))
        self.assertEqual(apply(c, refresh(c, result)), result)

    def test_three_way_preserves_both_edits_and_vetoes_overlaps(self):
        a = {"x": "first\nsecond\nthird\nfourth\nlast\n"}
        b = {"x": a["x"].replace("third", "local")}
        c = {"x": a["x"].replace("first", "remote")}
        with self.assertRaises(Refuse):
            apply(c, refresh(a, b))
        self.assertEqual(merge(a, b, c)["x"], c["x"].replace("third", "local"))
        with self.assertRaises(subprocess.CalledProcessError):
            merge(a, b, {"x": a["x"].replace("third", "upstream")})

    def test_move_function_and_preserve_other_identical_line(self):
        a = "fn enable() {\n    start();\n}\n"
        b = "fn second() {\n    start();\n}\n"
        self.assertEqual(port("a.rs", a+b, a.replace("start", "stop")+b, b+a),
                         b+a.replace("start", "stop"))

    def test_same_named_methods_have_distinct_owners(self):
        a = "impl Default for A {\n    fn default() -> Self {\n        build()\n    }\n}\n"
        b = a.replace("for A", "for B")
        changed = a.replace("build()", "build_safe()")
        self.assertEqual(port("a.rs", a+b, changed+b, b+a), b+changed)

    def test_rename_field_function_reorder_parameters_and_add_argument(self):
        a = "fn save(s: Settings, flag: bool) {\n    s.visible = flag;\n}\n"
        c = "fn store(mode: bool, cfg: Settings, id: i32) {\n    cfg.shown = mode;\n}\n"
        b = a.replace("= flag", "= !flag")
        got = port("a.rs", a, b, c, True)
        self.assertEqual(got, c.replace("= mode", "= !mode"))
        parse("a.rs", got)
        with self.assertRaises(Refuse):
            port("a.rs", a, b, c+c.replace("store", "another"), True)
        with self.assertRaises(Refuse):
            port("a.rs", a, b, c.replace("bool", "i32"), True)

    def test_refuse_malformed_files_and_metadata(self):
        for path, data in (("a.rs", "fn x( {"), ("a.c", "void f( {"),
                           ("a.json", '{"x":0,"x":1}'), ("PKGBUILD", "if then fi")):
            with self.subTest(path=path), self.assertRaises(ValueError):
                parse(path, data)
        for header in ("rename from a\n", "new file mode 120000\n", "--- a/../x\n"):
            with self.assertRaises(Refuse):
                apply({"x": "one\n"}, header + refresh({"x": "one\n"}, {"x": "two\n"}))

    def test_multiple_builds_and_conflicting_passes(self):
        runs = []
        candidates = [("one", "broken", {"x": "1"}), ("two", "valid", {"x": "2"})]

        def build(diff, files):
            runs.append(diff)
            if diff == "broken":
                raise subprocess.CalledProcessError(1, "build")

        self.assertEqual(select(candidates, build, print), ("two", "valid"))
        self.assertCountEqual(runs, ["broken", "valid"])
        with self.assertRaises(Refuse):
            select(candidates, lambda *_: None, print)

    def test_aur_add_delete_change_local_and_remote(self):
        def read(body, tail):
            src = ("pkgbase = sample\npkgver = 1\nsource = keep.patch\n"
                   "source_x86_64 = remote.diff::https://example.invalid/remote\n"
                   "sha256sums_x86_64 = " + body + "\nsource = " + tail + ".patch")
            return aur_metadata(src, "pkgname=ignored", lambda p: body)["patches"]
        self.assertEqual(delta(read("a", "old"), read("b", "new")),
                         {"modified": ["keep.patch", "remote.diff_x86_64"],
                          "added": ["new.patch"], "removed": ["old.patch"]})
        with self.assertRaises(Refuse):
            aur_metadata("<html>not a package</html>", "", self.fail)
