#!/usr/bin/env python3
"""Offline tests for PiG release selection and its pin-only updater."""
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / "pkgs/pig"
SELECTOR = PACKAGE / "latest-release.py"
UPDATER = PACKAGE / "update.sh"
EXPRESSION = PACKAGE / "default.nix"

RELEASES = [
    {"tag_name": "nightly", "draft": False, "prerelease": True},
    {"tag_name": "v0.8.0", "draft": False, "prerelease": False},
    {"tag_name": "v0.9.0", "draft": False, "prerelease": False},
    {"tag_name": "v0.10.0-rc.1", "draft": False, "prerelease": False},
    {"tag_name": "v1.0.0", "draft": True, "prerelease": False},
]
HASH = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="


class PigReleaseSelectionTests(unittest.TestCase):
    def select(self, releases):
        return subprocess.run(["python3", str(SELECTOR)], input=json.dumps(releases),
                              text=True, capture_output=True, check=False)

    def test_ignores_the_nightly_prerelease_and_drafts(self):
        result = self.select(RELEASES)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "0.9.0")

    def test_compares_versions_numerically(self):
        self.assertEqual(self.select([
            {"tag_name": "v0.9.0"}, {"tag_name": "v0.10.0"}, {"tag_name": "v0.9.12"},
        ]).stdout.strip(), "0.10.0")

    def test_fails_when_only_prereleases_exist(self):
        result = self.select([{"tag_name": "nightly", "prerelease": True}])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No stable PiG release", result.stderr)


class PigUpdaterTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.package = self.root / "pkgs/pig"
        self.package.mkdir(parents=True)
        for name in ("default.nix", "update.sh", "latest-release.py"):
            shutil.copy(PACKAGE / name, self.package / name)
        self.calls = self.root / "calls"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.stub("curl", 'printf "curl %s\\n" "$*" >> "$CALLS"\nexec cat "$FIXTURE"')
        self.stub("nix", 'printf "nix %s\\n" "$*" >> "$CALLS"\n'
                         'case "$*" in *"--unpack"*) printf \'{"hash": "%s"}\\n\' "$HASH" ;; '
                         '*) echo "unexpected nix call" >&2; exit 1 ;; esac')

    def stub(self, name, body):
        path = self.bin / name
        path.write_text("#!/usr/bin/env bash\nset -euo pipefail\n" + body + "\n")
        path.chmod(0o755)

    def pin(self, version):
        path = self.package / "default.nix"
        text, count = re.subn(r'(?m)^  version = "[^"]+";$', f'  version = "{version}";',
                              path.read_text())
        self.assertEqual(count, 1)
        path.write_text(text)

    def run_updater(self, releases=RELEASES):
        fixture = self.root / "releases.json"
        fixture.write_text(json.dumps(releases))
        return subprocess.run(["bash", str(self.package / "update.sh")], text=True,
                              capture_output=True, env={
                                  **os.environ, "PATH": f"{self.bin}:{os.environ['PATH']}",
                                  "FIXTURE": str(fixture), "HASH": HASH,
                                  "CALLS": str(self.calls)})

    def test_current_pin_is_a_no_op(self):
        self.pin("0.9.0")
        before = (self.package / "default.nix").read_text()
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("up to date (0.9.0)", result.stdout)
        self.assertEqual((self.package / "default.nix").read_text(), before)
        self.assertNotIn("--unpack", self.calls.read_text())

    def test_newer_release_rewrites_version_and_unpacked_hash(self):
        self.pin("0.8.0")
        result = self.run_updater()
        self.assertEqual(result.returncode, 0, result.stderr)
        text = (self.package / "default.nix").read_text()
        self.assertIn('version = "0.9.0";', text)
        self.assertIn(f'hash = "{HASH}";', text)
        # fetchFromGitHub wants the unpacked tree hash, not the tarball's.
        self.assertIn("store prefetch-file --unpack", self.calls.read_text())
        self.assertIn("archive/v0.9.0.tar.gz", self.calls.read_text())

    def test_older_release_is_refused(self):
        self.pin("0.9.0")
        result = self.run_updater([{"tag_name": "v0.8.0", "prerelease": False}])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not downgrading", result.stderr)
        self.assertIn('version = "0.9.0";', (self.package / "default.nix").read_text())


class PigPackageTests(unittest.TestCase):
    def test_builds_with_upstream_recipe_instead_of_a_local_copy(self):
        text = EXPRESSION.read_text()
        self.assertIn('pkgs.callPackage "${src}/nix/package.nix"', text)
        self.assertIn('rev = "v${version}"', text)
        self.assertIn("buildGo127Module = pkgs.buildGo127Module or pkgs.buildGoModule", text)
        # A local recipe would drift from upstream's: no vendored vendorHash or ldflags.
        self.assertNotIn("vendorHash", text)
        self.assertNotRegex(text, r"(?m)^\s*ldflags\s*=")
        self.assertNotIn("lib.fakeHash", text)

    def test_updater_is_executable_and_self_contained(self):
        self.assertTrue(UPDATER.stat().st_mode & 0o111)
        self.assertIn("set -euo pipefail", UPDATER.read_text())
        self.assertTrue((PACKAGE / "latest-release.py").exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
