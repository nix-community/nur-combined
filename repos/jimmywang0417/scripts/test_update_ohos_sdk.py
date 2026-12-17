"""Offline checks for the OpenHarmony SDK metadata and archive checksums."""

import base64
import hashlib
from pathlib import Path
import re
import tempfile
import unittest
from unittest.mock import patch

import update


class OpenHarmonyUpdateTests(unittest.TestCase):
    def setUp(self):
        self.item = {
            "kind": "ohos-sdk", "file": "default.nix", "versionUrl": "https://example.invalid/",
            "attribute": "ohos-sdk", "owner": "", "repo": "",
        }
        self.source = (update.ROOT / "pkgs/ohos-sdk/default.nix").read_text()
        current = update.current_version(self.source)
        prefix, _, build = current.rpartition(".")
        self.version = f"{prefix}.{int(build) + 1}"
        self.url = re.search(r'url = "([^"]+)";', self.source)[1]
        self.digest = hashlib.sha256(b"test sdk").hexdigest()
        self.hash = "sha256-" + base64.b64encode(bytes.fromhex(self.digest)).decode()
        self.metadata = (
            f"pkgname = ohos-sdk\n\tpkgver = {self.version}\n"
            f"\tsource = sdk.tar.gz::{self.url}\n\tsha256sums = {self.digest}\n"
        )
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.path = root / self.item["file"]
        self.path.write_text(self.source)
        root_patch = patch.object(update, "ROOT", root)
        root_patch.start()
        self.addCleanup(root_patch.stop)

    def test_check_does_not_download_then_update_requires_verified_archive(self):
        original = self.source.replace(self.url, "https://example.invalid/old.tar.gz")
        self.path.write_text(original)
        metadata = [self.metadata, self.digest + "\n"] * 2
        with patch.object(update, "read_sdk_metadata", side_effect=metadata) as read, \
             patch.object(update, "prefetch_url", return_value=self.hash) as prefetch:
            update.check_version(self.item)
            prefetch.assert_not_called()
            self.assertEqual(self.path.read_text(), original)
            self.assertTrue(update.update_ohos_sdk(self.item))
            read.assert_called_with(self.url + ".sha256")
            prefetch.assert_called_once_with(self.url)
        text = self.path.read_text()
        self.assertEqual(update.current_version(text), self.version)
        self.assertIn(f'url = "{self.url}";', text)
        self.assertIn(f'hash = "{self.hash}";', text)

    def test_rejects_untrusted_or_ambiguous_sources_before_prefetch(self):
        major, rest = self.version.split(".", 1)
        for metadata in (
            self.metadata.replace("mirrors.huaweicloud.com", "example.invalid"),
            self.metadata.replace("-public", "-private"),
            self.metadata + "source = unexpected\n",
            self.metadata.replace(self.version, "$(command)"),
            self.metadata.replace(self.version, f"{int(major) - 1}.{rest}"),
        ):
            with self.subTest(metadata=metadata), \
                 patch.object(update, "read_sdk_metadata", return_value=metadata) as read, \
                 patch.object(update, "prefetch_url") as prefetch:
                with self.assertRaises(SystemExit):
                    update.update_ohos_sdk(self.item)
                read.assert_called_once_with(self.item["versionUrl"])
                prefetch.assert_not_called()
                self.assertEqual(self.path.read_text(), self.source)

    def test_checksum_disagreement_or_republished_build_never_changes_pins(self):
        same = self.metadata.replace(self.version, update.current_version(self.source))
        for metadata, digest in ((self.metadata, "0" * 64), (same, self.digest),
                                 (self.metadata, self.digest)):
            with patch.object(update, "read_sdk_metadata", side_effect=[metadata, digest]), \
                 patch.object(update, "prefetch_url", return_value="wrong"):
                with self.assertRaises(SystemExit):
                    update.update_ohos_sdk(self.item)
                self.assertEqual(self.path.read_text(), self.source)


if __name__ == "__main__":
    unittest.main()
