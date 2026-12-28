"""Independent observable probes. Never run an upstream PKGBUILD or untrusted snippets."""

from functools import lru_cache
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

from .inputs import BACK, CC, DEFAULT, DSH, IDE, LOCALES, PANEL, TRAY
from .intent import FIELDS, GUARD, POSIX_GUARD, activation, defaults, token_function
from .syntax import function, parse, require, spelling


def tray(files):
    config, state = files["src/config.rs"], files["src/state.rs"]
    require(re.search(r"#\[serde\(default\)\]\s*pub struct Settings\s*\{", config),
            "missing serde defaults")
    for name in FIELDS:
        require(f"pub {name}: bool" in config and f"settings.{name}" in state,
                "daemon setting no longer consumed")
    values = tuple(spelling(n) == "true" for n in defaults(config))
    require(values == (False, False), "daemon lifecycle is not opt-in")
    return values


@lru_cache(maxsize=4)
def guard_probe(guard):
    # Only compile the exact reviewed guard with a fake token reader.
    require(guard in (GUARD, POSIX_GUARD), "token guard must precede every read")
    code = r'''
#include <stdio.h>
#include <string.h>
static int g_strcmp0(const char *a, const char *b) { return a ? strcmp(a, b) : -1; }
#define DEFAULT_URL "http://127.0.0.1:3080/"
static int reads;
static void load(const char *base_url) {
    ''' + guard + r'''
    reads++;
}
int main(void) {
    load(NULL); load("https://example.invalid/"); load(DEFAULT_URL "?x");
    load("http://127.0.0.1:3080.evil.invalid/"); printf("%d ", reads);
    load(DEFAULT_URL); printf("%d", reads);
}
'''
    with TemporaryDirectory() as d:
        cc = str(Path(d, "probe"))
        subprocess.run(["cc", "-Werror", "-x", "c", "-", "-o", cc], input=code,
                       check=True, text=True, timeout=20)
        observed = subprocess.check_output([cc], text=True, timeout=5)
        require(observed == "0 1", "token disclosure")
        return observed


def gtk(files):
    src = files["dsh-gtk.c"]
    root = parse("dsh-gtk.c", src)
    token = token_function(root).child_by_field_name("body")
    activation(root)
    first = next((n for n in token.named_children if n.type != "comment"), None)
    require(first and src.count("DSH_WEB_TOKEN") == spelling(token).count("DSH_WEB_TOKEN") == 1
            and src.count("read_token_from_journal()") == 1
            and src.count("#define DEFAULT_URL") == 1 and "#undef DEFAULT_URL" not in src
            and '#define DEFAULT_URL "http://127.0.0.1:3080/"' in src,
            "changed token source or destination")
    main = spelling(function(root, "main"))
    require('g_signal_lookup("activate", G_OBJECT_TYPE(indicator)) != 0' in src
            and "app_indicator_set_secondary_activate_target(indicator, mi_show);" in src,
            "missing indicator fallback")
    require(0 <= main.find("gtk_init_check(") < main.find('"--help"')
            < main.find("if (!has_display)") < main.find("bus = get_session_bus();"),
            "changed headless argument handling")
    return guard_probe(spelling(first))


def panel(files):
    settings = files[BACK+"settings.rs"]
    key = "linux_quick_panel_enabled"
    require(f'#[serde(default = "default_{key}")]\n    pub {key}: bool' in settings
            and f"{key}: default_{key}()" in settings
            and '#[serde(rename_all = "camelCase")]' in settings,
            "settings lost persistence")
    require(f"merged.{key} != existing.{key}" in files[BACK+"commands/settings.rs"]
            and f"if crate::settings::get_settings().{key} {{" in files[BACK+"tray.rs"]
            and f"if !crate::settings::get_settings().{key} {{" in files[BACK+"tray_panel.rs"],
            "inconsistent Linux tray state")
    require("linuxQuickPanelEnabled?: boolean" in files["src/types.ts"]
            and "onAutoSave({ linuxQuickPanelEnabled: value })" in files[PANEL],
            "UI setting not saved")
    for path in LOCALES:
        d = json.loads(files[path]).get("settings", {}).get("general", {})
        require(d.get("linuxQuickPanel") and d.get("linuxQuickPanelHelp"), "locale " + path)
    trace = []
    for value in ("true", "false"):
        rust = parse(BACK+"settings.rs", settings.replace(DEFAULT, value))
        body = function(rust, "default_"+key).child_by_field_name("body")
        fallback = spelling(body).strip("{} \n")
        require(fallback == value and f"settings.linuxQuickPanelEnabled ?? {fallback}"
                in files[PANEL].replace(DEFAULT, value), "different UI/backend fallbacks")
        for saved in (None, True, False):
            data = json.loads(json.dumps({} if saved is None else {"linuxQuickPanelEnabled": saved}))
            trace.append(data.get("linuxQuickPanelEnabled", json.loads(fallback)))
    return tuple(trace)


# Only these literal lines can be exercised. Reject substitutions, new
# commands and altered loop bodies, even when source data comes from GitHub.
LINKS = r'''  for _tool in hvigor ohpm hstack codelinter arkts-lsp; do
    ln -s "$cltRoot/$_tool" "$_pkg/tools/$_tool"
  done
  for _tool in arktsdoc apicompat codescanner appanalyzer; do
    ln -s "$cltExtra/$_tool" "$_pkg/tools/$_tool"
  done
  ln -s "$cltEmulator" "$_pkg/tools/emulator"
  ln -s "$cltRoot/tool/node" "$_pkg/tools/node"
  ln -s "$cltRoot/tool" "$_pkg/tools/tool"
  ln -s ../node/lib/node_modules "$_pkg/tools/lib/node_modules"
  ln -s "$cltSdk" "$_pkg/sdk"
  for _tool in hvigorw ohpm hstack codelinter arkts-lsp; do
    ln -s "$cltRoot/../../bin/$_tool" "$_pkg/tools/bin/$_tool"
  done
  for _tool in arktsdoc api-compat codescanner appanalyzer; do
    ln -s "$cltExtra/../../bin/$_tool" "$_pkg/tools/bin/$_tool"
  done
  ln -s "$cltRoot/emulator/Emulator" "$_pkg/tools/bin/Emulator"'''


@lru_cache(maxsize=2)
def links_probe():
    with TemporaryDirectory(prefix="tools with spaces ") as tmp:
        root = Path(tmp)
        env = dict(_pkg=str(root / "app"), cltRoot=str(root / "base/opt/cli"),
                   cltExtra=str(root / "extra/opt/tools"), cltEmulator=str(root / "emulator"),
                   cltSdk=str(root / "SDK"), PATH=os.defpath)
        for p in ("app/tools/lib", "app/tools/bin", "base/opt/cli/tool/node/lib/node_modules",
                  "base/opt/cli/emulator/Emulator", "extra/opt/tools",
                  "emulator", "SDK/default/openharmony/toolchains/hdc"):
            (root / p).mkdir(parents=True)
        for kind, tools in (("base", "hvigor ohpm hstack codelinter arkts-lsp"),
                            ("extra", "arktsdoc apicompat codescanner appanalyzer")):
            path = Path(env["cltRoot" if kind == "base" else "cltExtra"])
            for tool in tools.split():
                (path / tool).mkdir()
                (root/kind/"bin"/{"hvigor": "hvigorw", "apicompat": "api-compat"}.get(
                    tool, tool)).mkdir(parents=True)
        subprocess.run(["bash", "-eu", "-c", LINKS], env=env, cwd=root, timeout=5, check=True)
        require((root/"app/sdk/default/openharmony/toolchains/hdc").exists(), "SDK layout")
        result = tuple(sorted((str(p.relative_to(root)), str(p.resolve(strict=True).relative_to(root)))
                              for p in (root / "app").rglob("*") if p.is_symlink()))
        require(len(result) == 24, "missing tools")
        return result


def layout(files):
    src = files["PKGBUILD"]
    require('chmod 777 "$_pkg/tools/codelinter/linter/result"' not in src
            and 'rm -rf "$_pkg/sdk"' not in src and "if os.path.islink(p):" in src
            and 'rmdir "$_pkg/sdk"' in src and "scripts/patch-previewer.py" not in src,
            "unsafe SDK replacement")
    offset = 0
    for block in LINKS.splitlines():
        pos = src.find("\n" + block + "\n", offset)
        require(pos >= 0, "changed tool link: " + block)
        offset = pos + len(block) + 1
    return links_probe()


def observe(pkg, files):
    for p, s in files.items():
        require(not re.search(r"^(?:<{7}|={7}|>{7})(?: |$)", s, re.M), "merge marker")
        parse(p, s.replace(DEFAULT, "true"))
        if DEFAULT in s:
            parse(p, s.replace(DEFAULT, "false"))
    return {TRAY: tray, DSH: gtk, CC: panel, IDE: layout}[pkg](files)
