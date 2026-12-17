"""Exercise licensed-archive updates and fetching without a Huawei session."""

import hashlib
import importlib.util
from io import BytesIO
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

import update
from deveco_archives import CLT, REPO, STUDIO
from deveco_plugins import ASCF, CODE, LANCEDB, PLUGINS

PKG = update.ROOT / "pkgs/deveco-studio"
spec = importlib.util.spec_from_file_location("fetch_deveco", PKG / "fetch_deveco.py")
fetch = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fetch)


class HuaweiArchiveTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.pins = json.loads((PKG / "versions.json").read_text())
        self.path = self.root / "versions.json"
        self.original = json.dumps(self.pins)
        self.path.write_text(self.original)
        self.enterContext(patch.object(update, "ROOT", self.root))
        self.enterContext(patch.dict(os.environ, {"DEVECO_ARCHIVE_DIR": str(self.root)}))

    def item(self, name):
        return {"attribute": name, "file": self.path.name, "kind": "huawei-archive"}

    def archive(self, name, *, current=False, bad=False, plugin_id=None, extra=None, native=None):
        pin = self.pins[name]
        version = pin["version"]
        if not current:
            prefix, build = version.rsplit(".", 1)
            version = f"{prefix}.{int(build) + 1}"
        archive = self.root / pin["name"].replace(pin["version"], version)
        with ZipFile(archive, "w") as z:
            if name == CLT:
                z.writestr("command-line-tools/version.txt", f"# Version: {version}")
                z.writestr("command-line-tools/sdk/default/sdk-pkg.json", "{}")
            elif name == STUDIO:
                z.writestr("studio.dmg", "")
            elif name in PLUGINS:
                root, jar, expected = PLUGINS[name]
                data = BytesIO()
                with ZipFile(data, "w") as metadata:
                    metadata.writestr("META-INF/plugin.xml", (
                        f"<idea-plugin><id>{plugin_id or expected}</id>"
                        f"<version>{version}</version><vendor>Huawei</vendor></idea-plugin>"
                    ))
                z.writestr(f"{root}/lib/{jar}-{version}.jar", data.getvalue())
                if extra:
                    z.writestr(extra, "")
                if name == CODE:
                    db = self.pins[CODE]["lancedb"]["version"]
                    z.writestr(f"{root}/lancedb_server/node_modules/@lancedb/lancedb/package.json",
                               json.dumps({"name": "@lancedb/lancedb", "version": db,
                                           "optionalDependencies": {LANCEDB: native or db}}))
            else:
                z.writestr("package.json", json.dumps({
                    "name": "@ohos/ohpm-repo", "version": version.rsplit(".", 1)[0]
                }))
        digest = "0" * 64 if bad else hashlib.sha256(archive.read_bytes()).hexdigest()
        archive.with_suffix(".zip.sha256").write_text(f"{digest}  {archive.name}\n")
        return version

    def test_require_matched_pair_and_both_hashes(self):
        self.archive(CLT)
        with self.assertRaises(SystemExit):
            update.update_tools(self.item(CLT))
        self.archive(STUDIO, bad=True)
        with self.assertRaises(SystemExit):
            update.update_tools(self.item(STUDIO))
        self.assertEqual(self.path.read_text(), self.original)

    def test_paired_update_and_independent_registry(self):
        self.archive(CLT)
        latest = self.archive(STUDIO)
        update.check_version(self.item(CLT))
        self.assertEqual(self.path.read_text(), self.original)
        self.assertTrue(update.update_tools(self.item(STUDIO)))
        pins = json.loads(self.path.read_text())
        self.assertEqual([pins[n]["version"] for n in (STUDIO, CLT)], [latest, latest])
        self.assertEqual(pins[REPO], self.pins[REPO])
        self.archive(REPO)
        self.assertTrue(update.update_tools(self.item(REPO)))
        self.assertEqual(json.loads(self.path.read_text())[CLT], pins[CLT])

    def test_refuse_same_version_replacement(self):
        self.archive(REPO, current=True)
        with self.assertRaises(SystemExit):
            update.update_tools(self.item(REPO))
        self.assertEqual(self.path.read_text(), self.original)

    def test_plugins_have_independent_pins(self):
        expected = self.pins.copy()
        for name in (ASCF, CODE):
            version = self.archive(name)
            with patch("deveco_archives.stable_release") as registry:
                self.assertTrue(update.update_tools(self.item(name)))
                registry.assert_not_called()
            pins = json.loads(self.path.read_text())
            self.assertEqual(pins[name]["version"], version)
            expected[name] = pins[name]
            self.assertEqual(pins, expected)
        self.assertEqual(pins[CODE]["lancedb"], self.pins[CODE]["lancedb"])

    def test_refuse_unexpected_plugin_metadata_or_layout(self):
        for changes in ({"plugin_id": PLUGINS[ASCF][2]}, {"extra": f"{CODE}/../outside"},
                        {"native": "latest"}, {"bad": True}):
            with self.subTest(changes=changes):
                self.archive(CODE, **changes)
                with self.assertRaises(SystemExit):
                    update.update_tools(self.item(CODE))
                self.assertEqual(self.path.read_text(), self.original)

    def test_changed_binding_requires_a_pinned_linux_release(self):
        db = self.pins[CODE].pop("lancedb")
        self.path.write_text(json.dumps(self.pins))
        self.pins[CODE]["lancedb"] = db
        version = db["version"]
        self.archive(CODE)
        package = {
            "name": LANCEDB, "version": version, "os": ["linux"], "cpu": ["x64"],
            "license": "Apache-2.0", "main": "lancedb.linux-x64-gnu.node",
            "dist": {"tarball": f"https://registry.npmjs.org/{LANCEDB}/-/lancedb-linux-x64-gnu-{version}.tgz",
                     "integrity": db["hash"]},
        }
        with patch("deveco_archives.stable_release", return_value=package) as lookup:
            update.check_version(self.item(CODE))
            lookup.assert_not_called()
            package["scripts"] = {"install": "unexpected"}
            with self.assertRaises(SystemExit):
                update.update_tools(self.item(CODE))
            package.pop("scripts")
            self.assertTrue(update.update_tools(self.item(CODE)))
        self.assertEqual(json.loads(self.path.read_text())[CODE]["lancedb"], db)

    def test_fetch_cli_only_and_never_execute_agreement_prompt(self):
        with patch.object(fetch, "require_credentials"), patch.object(fetch, "find_hdx", return_value="hdx"), \
             patch.object(fetch, "run_hdx", return_value=(0, b"")) as run, \
             patch.object(fetch, "fetch_tool", return_value=self.path) as tool, \
             patch.object(fetch, "add_flat") as add, \
             patch("sys.argv", ["fetch-deveco", "--component", "cli"]):
            fetch.main()
            run.assert_called_once()
            tool.assert_called_once()
            self.assertEqual(tool.call_args.args[1], "cli")
            add.assert_called_once_with(self.path)
        with self.assertRaisesRegex(SystemExit, "agreement"):
            fetch.run_hdx("/bin/sh", ["-c", "echo 'Sign the agreement?'; read answer"], 3)

    def test_fetch_refuses_mismatched_bytes(self):
        pin = self.pins[CLT]
        signed = ("https://example.invalid/" + pin["name"] + "?token=redacted").encode()
        with patch.object(fetch, "run_hdx", return_value=(0, signed)), \
             patch.object(fetch, "download", side_effect=lambda url, path: path.write_bytes(b"bad")):
            with self.assertRaisesRegex(SystemExit, "SHA-256"):
                fetch.fetch_tool("hdx", "cli", self.root, pin)

    def test_fetch_selects_the_pinned_archive_among_multiple_links(self):
        pin = self.pins[STUDIO]
        pinned = "https://example.invalid/" + pin["name"] + "?token=redacted"
        output = ("https://example.invalid/devecostudio-mac-other.zip\n" + pinned).encode()
        with patch.object(fetch, "run_hdx", return_value=(0, output)), \
             patch.object(fetch, "download") as download, \
             patch.object(fetch, "flat_sri", return_value=pin["hash"]):
            fetch.fetch_tool("hdx", "mac", self.root, pin)
        download.assert_called_once_with(pinned, self.root / pin["name"])

    def test_scheduled_check_has_no_authority_to_replace_archive_pins(self):
        item = self.item(STUDIO) | {"owner": "example", "repo": "example"}
        prefix, build = self.pins[STUDIO]["version"].rsplit(".", 1)
        release = {"tag_name": f"v{prefix}.{int(build) + 1}-1"}
        with patch.dict(os.environ, {"DEVECO_ARCHIVE_DIR": ""}), \
             patch.object(update, "latest_release", return_value=release), \
             patch.object(update, "prefetch_url") as download:
            self.assertFalse(update.update_tools(item))
        download.assert_not_called()
        self.assertEqual(self.path.read_text(), self.original)


if __name__ == "__main__":
    unittest.main()
