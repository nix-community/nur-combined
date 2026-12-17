"""Offline checks for the matching DevEco Testing Hypium wheel set."""

import base64
import hashlib
from io import BytesIO
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch

import deveco_hypium as hypium


class HypiumUpdateTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "wheels.json"
        self.source = (
            Path(__file__).resolve().parents[1] / "pkgs/deveco-testing-hypium/wheels.json"
        ).read_text()
        self.path.write_text(self.source)
        self.current = json.loads(self.source)["version"]
        prefix, _, patch_number = self.current.rpartition(".")
        self.version = f"{prefix}.{int(patch_number) + 1}"
        self.digest = hashlib.sha256(b"wheel").digest()
        self.hash = "sha256-" + base64.b64encode(self.digest).decode()
        self.page = (
            f'<a href="../../hypium/{self.version}/hypium-{self.version}'
            f'-py3-none-any.whl#sha256={self.digest.hex()}">wheel</a>'
        )

    def test_huawei_index_rejects_untrusted_or_ambiguous_wheels(self):
        def index(page):
            stream = BytesIO(page.encode())
            stream.geturl = lambda: f"{hypium.BASE}/simple/hypium/"
            with patch("urllib.request.urlopen", return_value=stream):
                return hypium.wheel_index("hypium")

        self.assertEqual(index(self.page), {self.version: self.hash})
        for page in (
            self.page.replace("../../", "https://example.invalid/"),
            self.page.replace("hypium-", "xdevice-"),
            self.page.replace(self.version, self.current, 1),
            self.page.replace("sha256", "md5"),
            self.page.replace(".whl", ".tar.gz"),
            self.page * 2,
        ):
            with self.subTest(page=page), self.assertRaises(SystemExit):
                index(page)

    def test_check_fetches_no_wheels_and_update_verifies_all_four(self):
        prefetch = Mock(return_value=self.hash)
        with patch.object(hypium, "wheel_index", return_value={self.version: self.hash}):
            self.assertFalse(hypium.update_hypium(self.path, prefetch, check=True))
            prefetch.assert_not_called()
            self.assertEqual(self.path.read_text(), self.source)
            self.assertTrue(hypium.update_hypium(self.path, prefetch))
            self.assertEqual(prefetch.call_count, len(hypium.WHEELS))
            for name in hypium.WHEELS:
                filename = f"{name.replace('-', '_')}-{self.version}-py3-none-any.whl"
                prefetch.assert_any_call(f"{hypium.BASE}/{name}/{self.version}/{filename}")
            self.assertFalse(hypium.update_hypium(self.path, prefetch))
        result = json.loads(self.path.read_text())
        self.assertEqual(result["version"], self.version)
        self.assertEqual(result["hashes"], dict.fromkeys(hypium.WHEELS, self.hash))

    def test_incomplete_republished_or_unverified_set_leaves_pins_intact(self):
        release = {self.version: self.hash}
        for releases in (
            [release] * 3 + [{self.current: self.hash}],
            [{self.current: self.hash}] * 4,
            [release] * 4,
        ):
            prefetch = Mock(side_effect=[self.hash] * 3 + ["wrong"])
            with patch.object(hypium, "wheel_index", side_effect=releases), \
                 self.assertRaises(SystemExit):
                hypium.update_hypium(self.path, prefetch)
            self.assertEqual(self.path.read_text(), self.source)


if __name__ == "__main__":
    unittest.main()
