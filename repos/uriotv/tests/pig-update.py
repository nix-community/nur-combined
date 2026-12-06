#!/usr/bin/env python3
"""Offline tests for the PiG package that tracks upstream's default branch."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / "pkgs/pig"
UPDATER = PACKAGE / "update.sh"
EXPRESSION = PACKAGE / "default.nix"

SHA = "a" * 40
NEWER = "b" * 40
HASH = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="


class PigUpdaterTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.package = self.root / "pkgs/pig"
        self.package.mkdir(parents=True)
        for name in ("default.nix", "update.sh"):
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

    def pin(self, rev, date):
        path = self.package / "default.nix"
        text = path.read_text()
        text, n_rev = re.subn(r'(?m)^  rev = "[^"]+";$', f'  rev = "{rev}";', text)
        text, n_date = re.subn(r'(?m)^  date = "[^"]+";$', f'  date = "{date}";', text)
        self.assertEqual((n_rev, n_date), (1, 1))
        path.write_text(text)

    def run_updater(self, rev=SHA, date="2026-12-03"):
        fixture = self.root / "commit.json"
        fixture.write_text(json.dumps({"sha": rev, "commit": {"committer": {"date": f"{date}T02:56:23Z"}}}))
        return subprocess.run(["bash", str(self.package / "update.sh")], text=True,
                              capture_output=True, env={
                                  **os.environ, "PATH": f"{self.bin}:{os.environ['PATH']}",
                                  "FIXTURE": str(fixture), "HASH": HASH,
                                  "CALLS": str(self.calls)})

    def test_current_commit_is_a_no_op(self):
        self.pin(SHA, "2026-12-03")
        before = (self.package / "default.nix").read_text()
        result = self.run_updater(rev=SHA, date="2026-12-03")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("up to date (2026-12-03", result.stdout)
        self.assertEqual((self.package / "default.nix").read_text(), before)
        self.assertNotIn("--unpack", self.calls.read_text())

    def test_new_commit_rewrites_rev_date_and_unpacked_hash(self):
        self.pin(SHA, "2026-12-03")
        result = self.run_updater(rev=NEWER, date="2026-12-04")
        self.assertEqual(result.returncode, 0, result.stderr)
        text = (self.package / "default.nix").read_text()
        self.assertIn(f'rev = "{NEWER}";', text)
        self.assertIn('date = "2026-12-04";', text)
        self.assertIn(f'sha256 = "{HASH}";', text)
        self.assertIn("store prefetch-file --unpack", self.calls.read_text())
        self.assertIn(f"archive/{NEWER}.tar.gz", self.calls.read_text())

    def test_older_commit_date_is_refused(self):
        self.pin(NEWER, "2026-12-04")
        result = self.run_updater(rev=SHA, date="2026-12-03")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not going backwards", result.stderr)
        self.assertIn(f'rev = "{NEWER}";', (self.package / "default.nix").read_text())

    def test_malformed_commit_data_is_an_error(self):
        self.pin(SHA, "2026-12-03")
        fixture = self.root / "commit.json"
        fixture.write_text(json.dumps({"sha": "not-a-sha", "commit": {"committer": {"date": "x"}}}))
        result = subprocess.run(["bash", str(self.package / "update.sh")], text=True,
                                capture_output=True, env={
                                    **os.environ, "PATH": f"{self.bin}:{os.environ['PATH']}",
                                    "FIXTURE": str(fixture), "HASH": HASH,
                                    "CALLS": str(self.calls)})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("unexpected upstream commit data", result.stderr)


class PigPackageTests(unittest.TestCase):
    def setUp(self):
        self.text = EXPRESSION.read_text()

    def test_tracks_a_commit_and_its_date(self):
        self.assertRegex(self.text, r'(?m)^  rev = "[0-9a-f]{40}";$')
        self.assertRegex(self.text, r'(?m)^  date = "\d{4}-\d{2}-\d{2}";$')
        self.assertNotIn("rev = \"v${", self.text)

    def test_version_prefix_comes_from_the_source(self):
        # A release bump upstream must not require editing this file.
        self.assertIn("const PigVersion", self.text)
        self.assertIn('version = "${releaseVersion}-unstable-${date}"', self.text)

    def test_fetches_the_pinned_recipe_without_building_a_derivation(self):
        self.assertIn("src = builtins.fetchTarball {", self.text)
        self.assertIn('url = "https://github.com/MichaelKinsy/PiG/archive/${rev}.tar.gz";', self.text)
        self.assertRegex(self.text, r'sha256 = "sha256-[A-Za-z0-9+/]{43}=";')

    def test_builds_with_upstream_recipe_instead_of_a_local_copy(self):
        self.assertIn('pkgs.callPackage "${src}/nix/package.nix"', self.text)
        self.assertIn("buildGo127Module = pkgs.buildGo127Module or pkgs.buildGoModule", self.text)
        self.assertNotRegex(self.text, r"(?m)^\s*vendorHash\s*=")
        self.assertNotRegex(self.text, r"(?m)^\s*ldflags\s*=")

    def test_output_is_named_after_the_dated_version(self):
        self.assertIn('name = "pig-${version}";', self.text)
        self.assertIn("inherit version;", self.text)

    def test_updater_is_executable_and_self_contained(self):
        self.assertTrue(UPDATER.stat().st_mode & 0o111)
        self.assertIn("set -euo pipefail", UPDATER.read_text())
        self.assertFalse((PACKAGE / "latest-release.py").exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
