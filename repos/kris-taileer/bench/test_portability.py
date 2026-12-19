import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from portability import inspect, sha


class ReportChecks(unittest.TestCase):
    def setUp(self):
        temporary = TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        workspace = Path(temporary.name)
        self.source = workspace / "embedded-gzip"
        self.target = workspace / "out"
        self.target.mkdir()
        original = b"x" * 65535 + b"fixture"
        payload = b"payload"
        self.source.write_bytes(original)
        (self.target / "000001.bin").write_bytes(payload)
        self.case = {"input_sha256": sha(original), "expected": [sha(payload)], "intermediates": []}
        self.report = {
            "options": {"native_only": True},
            "artifacts": [
                {"id": 0, "path": None, "size": len(original), "depth": 0},
                {"id": 1, "path": "000001.bin", "size": len(payload), "depth": 1, "sha256": sha(payload)},
            ],
            "findings": [{"source": 0, "format": "gzip", "status": "complete", "offset": 65535, "output": 1}],
        }

    def check_report(self):
        (self.target / "report.json").write_text(json.dumps(self.report), encoding="utf-8")
        return inspect(self.source, self.target, self.case)

    def test_accepts_an_exact_report(self):
        self.assertEqual(self.check_report()["findings"][0]["output"], self.case["expected"][0])

    def test_rejects_files_missing_from_the_report(self):
        (self.target / "extra.bin").write_bytes(b"extra")
        with self.assertRaisesRegex(ValueError, "unreported outputs"):
            self.check_report()

    def test_rejects_report_without_the_source_artifact(self):
        self.report["artifacts"].pop(0)
        with self.assertRaisesRegex(ValueError, "missing source artifact"):
            self.check_report()

    def test_rejects_wrong_disk_output(self):
        (self.target / "000001.bin").write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "invalid artifact 1"):
            self.check_report()

    def test_rejects_wrong_provenance_with_correct_bytes(self):
        for field, wrong in (("offset", 65536), ("status", "rejected")):
            with self.subTest(field=field):
                finding = self.report["findings"][0]
                original = finding[field]
                finding[field] = wrong
                with self.assertRaisesRegex(ValueError, "missing expected findings"):
                    self.check_report()
                finding[field] = original
