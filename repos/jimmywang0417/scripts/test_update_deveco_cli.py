"""Offline checks for DevEco CLI stable-channel and npm lock updates."""

import base64
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import deveco_cli as cli


class DevEcoCliTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.path = self.root / "package-lock.json"
        self.item = {"file": self.path.name, "versionUrl": "https://example.invalid/stable"}
        source = Path(__file__).resolve().parents[1] / "pkgs/deveco-cli/package-lock.json"
        self.original = source.read_bytes()
        self.path.write_bytes(self.original)
        self.lock = json.loads(self.original)
        package = self.lock["packages"][cli.MODULE]
        self.current = package["version"]
        major, minor, patch_version, _ = cli.version_key(self.current)
        self.version = f"{major}.{minor}.{patch_version + 1}-stable"
        self.release = {
            "name": cli.PACKAGE, "license": "MIT", "version": self.version, "bin": cli.BIN,
            "dist": {
                "tarball": package["resolved"].replace(self.current, self.version),
                "integrity": "sha512-" + base64.b64encode(hashlib.sha512(b"example").digest()).decode(),
            },
        }
        package.update(version=self.version, resolved=self.release["dist"]["tarball"],
                       integrity=self.release["dist"]["integrity"])
        self.lock["packages"][""]["dependencies"][cli.PACKAGE] = self.version

    def mock_npm(self, args, *, cwd, env, **kwargs):
        self.assertIn("--ignore-scripts", args)
        self.assertIn("--package-lock-only", args)
        self.assertEqual(set(env), {"HOME", "PATH"})
        self.assertEqual(Path(env["HOME"]), cwd)
        self.assertEqual(json.loads((cwd / "package.json").read_text())["dependencies"],
                         {cli.PACKAGE: self.version})
        (cwd / self.path.name).write_text(json.dumps(self.lock))

    def test_check_never_invokes_npm_and_update_replaces_only_verified_lock(self):
        with patch.object(cli, "stable_release", return_value=self.release), \
             patch.object(cli.subprocess, "run", side_effect=self.mock_npm) as npm:
            self.assertFalse(cli.update_deveco_cli(self.item, self.root, check=True))
            npm.assert_not_called()
            self.assertEqual(self.path.read_bytes(), self.original)
            self.assertTrue(cli.update_deveco_cli(self.item, self.root))
            self.assertEqual(json.loads(self.path.read_bytes()), self.lock)
            self.assertFalse(cli.update_deveco_cli(self.item, self.root))
            npm.assert_called_once()

    def test_rejects_preview_downgrade_and_same_version_republish(self):
        major, minor, patch_version, _ = cli.version_key(self.current)
        for version in (self.current, self.version.replace("-stable", "-alpha"),
                        f"{major - 1}.{minor}.{patch_version}-stable"):
            release = copy.deepcopy(self.release)
            release["version"] = version
            release["dist"]["tarball"] = release["dist"]["tarball"].replace(self.version, version)
            with self.subTest(version=version), patch.object(cli, "stable_release", return_value=release), \
                 patch.object(cli.subprocess, "run") as npm, self.assertRaises(SystemExit):
                cli.update_deveco_cli(self.item, self.root)
            npm.assert_not_called()
            self.assertEqual(self.path.read_bytes(), self.original)

    def test_untrusted_dependency_or_bad_integrity_preserves_lock(self):
        packages = self.lock["packages"]
        dep = next(p for p in packages if p and p != cli.MODULE)
        for path, field, value in (
            (dep, "resolved", "https://example.invalid/other.tgz"),
            (dep, "hasInstallScript", True),
            (cli.MODULE, "integrity", "sha512-" + "A" * 86 + "=="),
        ):
            with self.subTest(field=field), patch.dict(packages[path], {field: value}), \
                 patch.object(cli, "stable_release", return_value=self.release), \
                 patch.object(cli.subprocess, "run", side_effect=self.mock_npm), self.assertRaises(SystemExit):
                cli.update_deveco_cli(self.item, self.root)
            self.assertEqual(self.path.read_bytes(), self.original)


if __name__ == "__main__":
    unittest.main()
