"""Offline checks for version-only GitHub release updates."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import update

ITEM = {
    "attribute": "example",
    "file": "default.nix",
    "owner": "example",
    "repo": "example",
    "kind": "github-version",
    "asset": "",
}


class ReleaseVersionUpdateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.path = self.root / "default.nix"
        # Exercise the generic rule with a four-part version, without
        # treating the licensed archives as version-only updates.
        pins = json.loads((update.ROOT / "pkgs/deveco-studio/versions.json").read_text())
        self.current = pins["deveco-studio"]["version"]
        prefix, build = self.current.rsplit(".", 1)
        self.next_version = f"{prefix}.{int(build) + 1}"
        self.source = (f'  version = "{self.current}";\n'
                       f'  dependencyVersion = "{self.current}";\n'
                       f'  hash = "{pins["deveco-studio"]["hash"]}";\n')
        self.path.write_text(self.source)
        root_patch = patch.object(update, "ROOT", self.root)
        root_patch.start()
        self.addCleanup(root_patch.stop)

    def test_pkgrel_of_the_same_version_is_left_alone(self):
        with patch.object(update, "latest_release", return_value={"tag_name": f"{self.current}-3"}), \
             patch.object(update, "prefetch_url") as prefetch:
            self.assertFalse(update.update_release_version(ITEM))
        prefetch.assert_not_called()
        self.assertEqual(self.path.read_text(), self.source)

    def test_rewrites_only_the_version_string(self):
        with patch.object(update, "latest_release", return_value={"tag_name": f"v{self.next_version}-1"}), \
             patch.object(update, "prefetch_url") as prefetch:
            self.assertTrue(update.update_release_version(ITEM))
        self.assertEqual(self.path.read_text(), self.source.replace(self.current, self.next_version, 1))
        prefetch.assert_not_called()

    def test_a_url_tag_is_refused(self):
        with patch.object(update, "latest_release", return_value={"tag_name": "https://example.invalid/a"}), \
             patch.object(update, "prefetch_url") as prefetch:
            with self.assertRaises(SystemExit):
                update.update_release_version(ITEM)
        prefetch.assert_not_called()
        self.assertEqual(self.path.read_text(), self.source)


if __name__ == "__main__":
    unittest.main()
