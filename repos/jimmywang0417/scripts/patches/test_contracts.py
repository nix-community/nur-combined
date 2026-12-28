"""Integration probes use the actual Nix inputs, never copies of upstream fixtures."""

import unittest

from .contracts import observe
from .engine import Absorbed, apply, protect, refresh, repair
from .inputs import CC, DSH, IDE, PANEL, ROOT, RULES, TRAY, patch_path, source
from .intent import dsh
from .syntax import Refuse


def mutate(files, path, old, replacement):
    if old not in files[path]:
        raise AssertionError("lost mutation anchor: " + old)
    return {**files, path: files[path].replace(old, replacement, 1)}


class Contracts(unittest.TestCase):
    def test_pinned_sources_and_mutations(self):
        for pkg, path, old, new in (
            (TRAY, "src/config.rs", "auto_start_daemon: false", "auto_start_daemon: true"),
            (DSH, "dsh-gtk.c", "!= 0) return;", "== 0) return;"),
            (CC, PANEL, "linuxQuickPanelEnabled: value", "linuxQuickPanelEnabled: !value"),
            (IDE, "PKGBUILD", 'ln -s "$cltSdk"', 'ln -s "$cltExtra"'),
        ):
            with self.subTest(pkg=pkg):
                files = source(pkg, ROOT)
                patch = (ROOT/patch_path(pkg)).read_text()
                expected = apply(files, patch)
                checked = []
                label, result = repair(pkg, files, files, patch,
                                       lambda diff, src: checked.append(src))
                self.assertEqual(result, patch)
                self.assertIn(expected, checked)
                self.assertEqual(len(checked), 2 if pkg == DSH else 1)
                self.assertEqual(label, "context")
                changed = mutate(expected, path, old, new)
                with self.assertRaises(ValueError):
                    observe(pkg, changed)
                with self.assertRaises(Refuse):
                    protect(pkg, files, expected, files, changed)
                with self.assertRaises(Absorbed):
                    repair(pkg, files, expected, patch, self.fail)
                print(f"{pkg} rejected mutation and recognized upstream adoption")

    def test_reuse_a_prior_resolution_only_after_revalidation(self):
        original = source(DSH, ROOT)
        new = mutate(original, "dsh-gtk.c", "static void load_with_token(void) {",
                     "static void load_with_token(void) {\n    /* moved code */")
        known = refresh(new, dsh(new))
        tampered = known.replace("!= 0) return;", "== 0) return;")
        validated = []
        name, diff = repair(DSH, original, new, (ROOT/patch_path(DSH)).read_text(),
                            lambda p, _: validated.append(p),
                            [("invalid", tampered), ("verified", known)])
        self.assertEqual(name, "history verified")
        self.assertIn(diff, validated)
        self.assertNotIn(tampered, validated)

    def test_guard_is_first_even_after_rename(self):
        original = source(DSH, ROOT)["dsh-gtk.c"]
        renamed = original.replace("on_indicator_activate", "activate_window")
        files = {"dsh-gtk.c": renamed.replace("load_with_token", "retry_session")}
        candidate = dsh(files)
        self.assertEqual(observe(DSH, candidate), "0 1")
        self.assertIn("G_CALLBACK(activate_window)", candidate["dsh-gtk.c"])
        with self.assertRaises(Refuse):
            observe(DSH, mutate(candidate, "dsh-gtk.c", "if (g_strcmp0(base_url",
                                'g_getenv("DSH_WEB_TOKEN"); if (g_strcmp0(base_url'))


if __name__ == "__main__":
    unittest.main()
