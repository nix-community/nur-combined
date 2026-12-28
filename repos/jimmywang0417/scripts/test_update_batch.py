"""Exercise the CI update loop with a real Git index and offline package steps."""

from contextlib import redirect_stdout
from io import StringIO
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import update
import update_batch as batch


def rule(name, kind="github-asset", **kwargs):
    return {"attribute": name, "kind": kind, "file": f"pkgs/{name}/default.nix", **kwargs}


class BatchTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name) / "repo"
        root.mkdir()
        self.summary = root.parent / "summary"
        self.enterContext(patch.dict(os.environ, {
            "UPDATE_KINDS": "", "GITHUB_STEP_SUMMARY": str(self.summary),
            "GIT_CONFIG_COUNT": "0", "GIT_CONFIG_GLOBAL": os.devnull,
        }))
        self.enterContext(patch.object(update, "ROOT", root))
        self.items = []
        self.enterContext(patch.object(update, "load_updates", return_value=self.items))
        self.step = self.enterContext(patch.object(batch, "run_step", return_value=0))
        self.log = self.enterContext(redirect_stdout(StringIO()))
        batch.git("init", "-q")
        batch.git("config", "core.autocrlf", "false")

    def checkout(self, *items):
        self.items.extend(items)
        for item in items:
            path = update.ROOT / item["file"]
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"old\n")
            if item["kind"] == "github-source" or item.get("cargoLock"):
                path.with_name("Cargo.lock").write_bytes(b"old lock\n")
        batch.git("add", "pkgs")
        batch.git("-c", "user.name=Test", "-c", "user.email=test@example.org", "commit", "-qm", "base")

    def test_failed_build_and_partial_source_update_do_not_block_other_packages(self):
        self.checkout(rule("first"), rule("tray", "github-rev", cargoLock=True),
                      rule("crm", "github-source"), rule("last", tagPrefix=""))

        def step(command, limit, **kwargs):
            if command[0] == "nix":
                return int(command[-1] == ".#tray")
            name = command[-1]
            path = update.ROOT / "pkgs" / name
            (path / "default.nix").write_bytes(b"new\n")
            if name in ("tray", "crm"):
                (path / "Cargo.lock").write_bytes(b"new lock\n")
            return 124 if name == "crm" else 0

        self.step.side_effect = step
        batch.main()
        self.assertEqual(batch.git("diff"), "")
        self.assertEqual(batch.git("diff", "--cached", "--name-only").splitlines(),
                         ["pkgs/first/default.nix", "pkgs/last/default.nix"])
        for name in ("tray", "crm"):
            path = update.ROOT / "pkgs" / name
            self.assertEqual((path / "default.nix").read_bytes(), b"old\n")
            self.assertEqual((path / "Cargo.lock").read_bytes(), b"old lock\n")
        summary = self.summary.read_text(encoding="utf-8")
        self.assertIn("tray: build failed", summary)
        self.assertIn("crm: update timed out", summary)
        self.assertIn("2 updated, 0 unchanged, 2 failed", summary)
        self.assertEqual(self.log.getvalue().count("::warning::"), 2)

    def test_shared_manifest_restores_the_last_accepted_version(self):
        manifest = "pkgs/deveco-studio/versions.json"
        self.checkout(rule("studio", "huawei-archive", file=manifest),
                      rule("plugin", "huawei-archive", file=manifest))

        def step(command, limit, **kwargs):
            (update.ROOT / manifest).write_bytes(command[-1].encode())
            return int(command[-1] == "plugin")

        self.step.side_effect = step
        batch.main()
        self.assertEqual(batch.git("show", ":" + manifest), "studio")
        self.assertEqual(batch.git("diff"), "")

    def test_failure_without_an_accepted_update_fails_after_the_last_rule(self):
        self.checkout(rule("bad"), rule("current", tagPrefix="v"))
        self.step.side_effect = [1, 0]
        with self.assertRaisesRegex(SystemExit, "no changes passed"):
            batch.main()
        self.assertEqual(self.step.call_count, 2)
        self.assertIn("0 updated, 1 unchanged, 1 failed", self.summary.read_text(encoding="utf-8"))
        self.assertEqual(batch.git("status", "--porcelain"), "")

    def test_daily_noop_skips_weekly_rules_and_builds(self):
        self.checkout(rule("weekly"), rule("daily", daily=True, tagPrefix="v"),
                      rule("theme", "github-rev"))
        os.environ["UPDATE_KINDS"] = "github-rev,daily"
        batch.main()
        self.assertEqual([call.args[0][-1] for call in self.step.call_args_list], ["daily", "theme"])
        self.assertEqual(batch.git("status", "--porcelain"), "")

    def test_dirty_checkout_is_never_modified(self):
        item = rule("demo")
        self.checkout(item)
        (update.ROOT / item["file"]).write_bytes(b"local")
        batch.git("add", item["file"])
        with self.assertRaisesRegex(SystemExit, "clean checkout"):
            batch.main()
        self.step.assert_not_called()
        self.assertEqual(batch.git("show", ":" + item["file"]), "local")

    def test_unexpected_paths_cannot_be_staged(self):
        self.checkout(rule("one"), rule("two"))

        def step(*args, **kwargs):
            (update.ROOT / "pkgs/two/default.nix").write_bytes(b"x")
            return 0

        self.step.side_effect = step
        with self.assertRaisesRegex(SystemExit, "unexpected update paths"):
            batch.main()
        self.assertEqual(batch.git("diff", "--cached"), "")

    def test_patch_and_lock_are_atomic_even_on_timeout_and_late_build_failure(self):
        self.checkout(rule("first"), rule("paseo-tray", "github-rev", cargoLock=True))
        path = update.ROOT / "pkgs/paseo-tray/manual-daemon.patch"
        path.write_text("original")
        batch.git("add", str(path))
        batch.git("-c", "user.name=Test", "-c", "user.email=test@example.org", "commit", "-qm", "patch")

        def step(command, limit, **kwargs):
            if command[0] == "nix":
                return int(fail == "build")
            if "-m" in command:
                self.assertFalse(kwargs.get("token"))
                path.write_text("repaired")
                return 124 if fail == "repair" else 0
            folder = update.ROOT / "pkgs" / command[-1]
            (folder / "default.nix").write_text("new")
            if command[-1] == "paseo-tray":
                (folder / "Cargo.lock").write_text("new lock")
            return 0

        self.step.side_effect = step
        for fail in ("repair", "build", None):
            with self.subTest(fail=fail):
                batch.main()
                self.assertFalse(batch.git("diff"))
                staged = batch.git("diff", "--cached", "--name-only").splitlines()
                self.assertIn("pkgs/first/default.nix", staged)
                self.assertEqual(len(staged), 1 if fail else 4)
                self.assertEqual(path.read_text(), "original" if fail else "repaired")
                batch.git("restore", "--source=HEAD", "--worktree", "--staged", "--", "pkgs")

    def test_existing_validation_targets(self):
        self.assertEqual(batch.build_targets(rule("plain")), [])
        self.assertEqual(batch.build_targets(rule("cc-switch", "cc-switch")), [".#cc-switch"])
        self.assertEqual(batch.build_targets(rule("tag", tagPrefix="")), [".#tag"])
        self.assertEqual(batch.build_targets(rule("sdk", "ohos-sdk")), [".#sdk"])
        for kind in ("deveco-cli", "deveco-hypium"):
            self.assertEqual(batch.build_targets(rule("tool", kind)), [".#tool.tests.runtime"])
        self.assertEqual(batch.build_targets(rule("typora", "typora-plugin")), [
            ".#typora", ".#typora.tests.layout", ".#typora.tests.runtime", ".#typora.tests.gui",
        ])
