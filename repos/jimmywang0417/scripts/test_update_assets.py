"""Offline coverage of opt-in release rules and pinned Rust sources."""

import base64
import os
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch

import update

SRI = "sha256-" + base64.b64encode(bytes(32)).decode()
DIGEST = "sha256:" + "00" * 32
BUN = {
    "kind": "github-asset", "owner": "maci0", "repo": "paseo-bun",
    "attribute": "paseo-bun", "file": "default.nix",
    "asset": "paseo-bun-desktop-{version}-linux-x64-aot.tar.gz",
    "tagPrefix": "bun-aot-v", "versionPattern": r"[0-9]+\.[0-9]+\.[0-9]+-bun\.[0-9]+",
}


def release(version, item=BUN):
    asset = item["asset"].format(version=version)
    return {"tag_name": item["tagPrefix"] + version,
            "assets": [{"name": asset, "digest": DIGEST}]}


class ReleaseRuleTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which("nix"), "requires Nix to read updates.nix")
    def test_paseo_bun_skips_source_only_releases(self):
        item = next(rule for rule in update.load_updates() if rule["attribute"] == "paseo-bun")
        releases = [
            {"tag_name": "v1.2.3-11", "assets": []},
            {**release("1.2.3-bun.11"), "assets": []},
            release("1.2.3-bun.9"),
            release("1.2.3-bun.10"),
        ]
        with patch.object(update, "github_json", return_value=releases) as github:
            version, url, digest = update.checked_release(item)
        self.assertEqual(version, "1.2.3-bun.10")
        github.assert_called_once_with("https://api.github.com/repos/maci0/paseo-bun/releases?per_page=100")
        self.assertEqual(url, (
            "https://github.com/maci0/paseo-bun/releases/download/bun-aot-v1.2.3-bun.10/"
            "paseo-bun-desktop-1.2.3-bun.10-linux-x64-aot.tar.gz"
        ))
        self.assertEqual(digest, SRI)


class AssetTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.path = root / "default.nix"
        self.original = 'version = "0.21.3-bun.1";\nhash = "sha256-old";\n'
        self.path.write_text(self.original)
        self.enterContext(patch.object(update, "ROOT", root))
        self.latest_release = self.enterContext(patch.object(update, "latest_release"))
        self.prefetch_url = self.enterContext(patch.object(update, "prefetch_url"))
        self.enterContext(patch.dict(os.environ, {"UPDATE_KINDS": ""}))
        self.prefetch_url.return_value = SRI

    def test_revision_and_tag_are_preserved(self):
        self.latest_release.return_value = release("0.21.3-bun.10")
        self.assertTrue(update.update_asset(BUN))
        self.prefetch_url.assert_called_once_with(
            "https://github.com/maci0/paseo-bun/releases/download/bun-aot-v0.21.3-bun.10/"
            "paseo-bun-desktop-0.21.3-bun.10-linux-x64-aot.tar.gz")
        self.assertIn("0.21.3-bun.10", self.path.read_text())
        self.assertIn(SRI, self.path.read_text())

    def test_bad_releases_never_replace_pins(self):
        good = release("0.21.4-bun.1")
        for bad in [
            {**good, "tag_name": "v0.21.4"},
            {**good, "tag_name": "bun-aot-v0.21.4-bun.1/extra"},
            {**good, "prerelease": True}, {**good, "draft": True},
            {**good, "assets": []},
            {**good, "assets": [{"name": "linux-arm64", "digest": DIGEST}]},
            {**good, "assets": [{**good["assets"][0], "digest": None}]},
            {**good, "assets": [{**good["assets"][0], "digest": "sha256:" + "11" * 32}]},
        ]:
            with self.subTest(bad=bad), self.assertRaises(SystemExit):
                self.latest_release.return_value = bad
                update.update_asset(BUN)
            self.assertEqual(self.path.read_text(), self.original)

    def test_same_release_and_older_release_are_not_downloaded(self):
        self.path.write_text(self.original.replace("sha256-old", SRI))
        for version in ("0.21.3-bun.1", "0.21.2-bun.9"):
            self.latest_release.return_value = release(version)
            self.assertFalse(update.update_asset(BUN))
        self.prefetch_url.assert_not_called()

    def test_replaced_asset_without_a_version_change_is_reported(self):
        self.latest_release.return_value = release("0.21.3-bun.1")
        for operation in (update.check_version, update.update_asset):
            with self.assertRaisesRegex(SystemExit, "digest changed"):
                operation(BUN)
        self.assertEqual(self.path.read_text(), self.original)
        self.prefetch_url.assert_not_called()

    def test_check_only_looks_up_selected_package_and_never_writes(self):
        self.latest_release.return_value = release("0.21.4-bun.1")
        with patch.object(update, "load_updates", return_value=[BUN, {"attribute": "other"}]), \
             patch("sys.argv", ["update.py", "--check", "paseo-bun"]):
            update.main()
        self.assertEqual(self.path.read_text(), self.original)
        self.prefetch_url.assert_not_called()
        self.latest_release.assert_called_once_with("maci0", "paseo-bun")

    def test_highest_stable_linux_build(self):
        item = {**BUN, "asset": "EAC_{version}_amd64.deb", "tagPrefix": "v",
                "findAsset": True}
        del item["versionPattern"]
        self.path.write_text(self.original.replace("0.21.3-bun.1", "5.3.6"))
        with patch.object(update, "github_json", return_value=[
            {"tag_name": "v6.0.0", "assets": [{"name": "EAC_6.0.0_arm64.deb"}]},
            {**release("5.4.0", item), "prerelease": True},
            release("5.3.7", item), release("5.3.10", item),
        ]):
            self.assertTrue(update.update_asset(item))
        self.assertIn("5.3.10", self.path.read_text())
        self.latest_release.assert_not_called()

    def test_token_monitor_requires_appimage_for_the_exact_app_version(self):
        item = {
            "attribute": "token-monitor", "file": "default.nix", "kind": "github-asset",
            "owner": "Javis603", "repo": "token-monitor", "tagPrefix": "v",
            "asset": "Token-Monitor-{version}.AppImage",
        }
        original = self.original.replace("0.21.3-bun.1", "0.99.0")
        self.path.write_text(original)
        stale = release("0.99.0", item)
        self.latest_release.return_value = {**stale, "tag_name": "v0.100.0"}
        with self.assertRaisesRegex(SystemExit, "no stable release"):
            update.update_asset(item)
        self.assertEqual(self.path.read_text(), original)
        self.prefetch_url.assert_not_called()

        self.latest_release.return_value = release("0.100.0", item)
        self.assertTrue(update.update_asset(item))
        self.prefetch_url.assert_called_once_with(
            "https://github.com/Javis603/token-monitor/releases/download/v0.100.0/"
            "Token-Monitor-0.100.0.AppImage")
        self.assertIn('version = "0.100.0";', self.path.read_text())

    def test_daily_filter_includes_only_opted_in_assets_and_selected_kinds(self):
        token = {**BUN, "attribute": "token-monitor", "daily": True}
        tray = {"attribute": "paseo-tray", "kind": "github-rev"}
        with patch.object(update, "load_updates", return_value=[BUN, token, tray]), \
             patch.dict(os.environ, {"UPDATE_KINDS": "github-rev,daily"}), \
             patch.object(update, "check_version") as check, \
             patch("sys.argv", ["update.py", "--check"]):
            update.main()
        self.assertEqual([c.args[0] for c in check.call_args_list], [token, tray])

    def test_second_download_failure_keeps_both_pins(self):
        original = self.original + 'sourceHash = "sha256-extra";\n'
        self.path.write_text(original)
        self.latest_release.return_value = release("0.22.0-bun.1")
        self.prefetch_url.side_effect = [SRI, OSError("download failed")]
        with self.assertRaises(OSError):
            update.update_asset({**BUN, "sourceArchive": True})
        self.assertEqual(self.path.read_text(), original)

    def test_unprefixed_release_and_license_archive(self):
        item = {**BUN, "tagPrefix": "", "sourceArchive": True}
        self.path.write_text(self.original + 'sourceHash = "sha256-extra";\n')
        self.latest_release.return_value = release("0.22.0-bun.1", item)
        self.assertTrue(update.update_asset(item))
        self.assertEqual(self.path.read_text().count(SRI), 2)
        self.assertEqual(self.prefetch_url.call_args.args[0],
                         "https://codeload.github.com/maci0/paseo-bun/tar.gz/refs/tags/0.22.0-bun.1")

    def test_source_archive_without_cargo(self):
        self.path.write_text(self.original.replace("0.21.3-bun.1", "0.1.3"))
        item = {"file": "default.nix", "attribute": "dsh-gtk", "owner": "abcabc0330",
                "repo": "dsh-gtk", "kind": "github-archive", "asset": "", "tagPrefix": "v"}
        self.latest_release.return_value = {"tag_name": "v0.1.4", "assets": []}
        self.assertTrue(update.update_asset(item))
        self.prefetch_url.assert_called_once_with(
            "https://github.com/abcabc0330/dsh-gtk/archive/v0.1.4.tar.gz")

    def test_legacy_item_keeps_its_update_rule(self):
        self.latest_release.return_value = {"tag_name": "v2.0.0"}
        item = {k: v for k, v in BUN.items() if k not in ("versionPattern", "tagPrefix")}
        self.assertTrue(update.update_asset(item))
        self.assertIn("/download/v2.0.0/", self.prefetch_url.call_args.args[0])

    def test_cargo_lock_comes_from_same_prefetched_commit(self):
        item = {**BUN, "kind": "github-rev", "cargoLock": True}
        old = 'version = "0-unstable-2026-11-29";\nrev = "' + 'a' * 40 + '";\nhash = "sha256-old";'
        self.path.write_text(old)
        lock = self.path.with_name("Cargo.lock")
        lock.write_text("old lock")
        src = self.path.parent / "src"
        src.mkdir()
        with patch.object(update, "latest_commit", return_value=("b" * 40, "2026-12-07")), \
             patch.object(update, "prefetch_tree", return_value={"hash": SRI, "storePath": str(src)}):
            with self.assertRaises(FileNotFoundError):
                update.update_rev(item)
            self.assertEqual(self.path.read_text(), old)
            self.assertEqual(lock.read_text(), "old lock")
            (src / "Cargo.lock").symlink_to(lock)
            with self.assertRaisesRegex(SystemExit, "symlinked"):
                update.update_rev(item)
            (src / "Cargo.lock").unlink()
            (src / "Cargo.lock").write_text('# [[package]]\nversion = 4\n')
            with self.assertRaisesRegex(SystemExit, "missing Cargo"):
                update.update_rev(item)
            self.assertEqual(self.path.read_text(), old)
            self.assertEqual(lock.read_text(), "old lock")
            (src / "Cargo.lock").write_text('version = 4\n[[package]]\nname = "tray"\n')
            self.assertTrue(update.update_rev(item))
            self.assertEqual(lock.read_bytes(), (src / "Cargo.lock").read_bytes())
            self.assertIn("b" * 40, self.path.read_text())
