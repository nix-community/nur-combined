from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import cc_pins
import update


class CCPins(unittest.TestCase):
    def setUp(self):
        self.original = (update.ROOT / "pkgs/cc-switch/default.nix").read_text()

    def test_pin_roles_and_reject_unexpected_recipes(self):
        hashes = ["sha256-" + c*43 + "=" for c in "BCE"]
        text = cc_pins.replace_pins(self.original, "9.8.7", *hashes)
        self.assertIn(f'cargoHash = "{hashes[1]}"', text)
        self.assertLess(text.index(hashes[0]), text.index(hashes[1]))
        self.assertLess(text.index(hashes[1]), text.index(hashes[2]))
        with self.assertRaises(ValueError):
            cc_pins.replace_pins(text, "9.8.7-beta", *hashes)
        with self.assertRaises(ValueError):
            cc_pins.replace_pins(text.replace("cargoHash", "hash"), "9.8.7", *hashes)

    @patch("cc_pins.subprocess.run")
    @patch("cc_pins.subprocess.check_output")
    def test_reject_wrong_fixed_output(self, output, build):
        drv = "/nix/store/example.drv"
        output.return_value = drv
        err = (f"error: hash mismatch in fixed-output derivation '{drv}':\n"
               f"  specified: {cc_pins.ZERO}\n  got: sha256-{'B'*43}=\n")
        build.return_value = subprocess.CompletedProcess([], 1, stderr=err)
        self.assertEqual(cc_pins.fixed_output(Path("."), "pnpmDeps"), "sha256-"+"B"*43+"=")
        build.return_value = subprocess.CompletedProcess([], 1, stderr=err.replace(drv, drv+"-other"))
        with self.assertRaises(ValueError):
            cc_pins.fixed_output(Path("."), "pnpmDeps")

    def test_no_write_on_unverified_source(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            path = root / "recipe.nix"
            path.write_text(self.original)
            with patch.object(update, "ROOT", root), patch.object(update, "latest_version",
                      return_value="invalid"), self.assertRaises(SystemExit):
                update.update_cc({"owner": "owner", "repo": "repo", "file": path.name})
            self.assertEqual(path.read_text(), self.original)
