#!/usr/bin/env python3
"""Adapt upstream Android sources for the Compose Desktop port.

Drops Android-only subsystems (Android Auto, launcher icons, music recognition,
MediaStore local media, Cast, Discord RPC, AOD, widgets, USB bit-perfect) and
applies the remaining cross-file rewrites in a single pass.
"""
import os
import re
import shutil
from pathlib import Path

ROOT = Path("app/src/main/kotlin/moe/rukamori/archivetune")

DROP_DIRS = [
    "androidauto",
    "appicon",
    "musicrecognition",
    "localmedia",
    "cast",
    "discord",
    "aod",
    "widget",
    "playback/bitperfect",
    "ui/screens/musicrecognition",
]

DROP_FILES = [
    "MainActivity.kt",
    "DebugActivity.kt",
    "RestoreBackupFileActivity.kt",
    "playback/MediaSessionNavigationPlayer.kt",
    "playback/ModuleMediaSource.kt",
    "playback/CrossfadeHandler.kt",
    "playback/SwappableLocalPlayer.kt",
    "modules/ModuleAuthorizationActivity.kt",
    "settings/AppLocaleApplier.kt",
    "ui/component/TvNavigationRail.kt",
    "ui/player/AodClockWidget.kt",
    "ui/player/AodTouchLockOverlay.kt",
    "ui/screens/library/LocalSongScreen.kt",
    "ui/screens/settings/AndroidAutoSettings.kt",
    "ui/screens/settings/AodCustomizedScreen.kt",
    "ui/screens/settings/DiscordSettings.kt",
    "ui/screens/settings/IconScreen.kt",
    "ui/screens/settings/LocalSongSettings.kt",
    "utils/DiscordRPC.kt",
    "viewmodels/AndroidAutoSettingsViewModel.kt",
    "viewmodels/IconViewModel.kt",
    "viewmodels/LocalSongsViewModel.kt",
    "viewmodels/MusicRecognitionDetailsViewModel.kt",
    "viewmodels/MusicRecognitionViewModel.kt",
]

DROP_ROUTE_SCREENS = [
    "AndroidAutoSettings",
    "AodCustomizedScreen",
    "DiscordSettings",
    "IconScreen",
    "LocalSongScreen",
    "LocalSongSettings",
    "MusicRecognitionDetailsScreen",
    "MusicRecognitionScreen",
]

DROP_IMPORT_RE = re.compile(
    r"^import moe\.rukamori\.archivetune\.(?:"
    r"(?:androidauto|appicon|musicrecognition|localmedia|cast|discord|ui\.screens\.musicrecognition)\..*"
    r"|viewmodels\.(?:AndroidAutoSettings|Icon|LocalSongs|MusicRecognition|MusicRecognitionDetails)ViewModel"
    r"|ui\.screens\.settings\.(?:AndroidAutoSettings|IconScreen|DiscordSettings|AodCustomizedScreen|LocalSongSettings(?:Route)?)"
    r"|ui\.screens\.library\.LocalSongScreen"
    r"|ui\.player\.(?:AodClockWidget|AodTouchLockOverlay)"
    r"|settings\.AppLocaleApplier"
    r"|utils\.DiscordRPC"
    r")$\n?",
    re.M,
)

# Media3 is Java upstream so `import pkg.Class.CONST` is valid there; our stubs
# are Kotlin companion objects, which require `import pkg.Class.Companion.CONST`.
COMPANION_IMPORT_RE = re.compile(
    r"^import (androidx\.media3\.[A-Za-z0-9_.]*?\.[A-Z][A-Za-z0-9_]*)\.([A-Z][A-Z0-9_]{2,})$",
    re.M,
)
COMPOSABLE_CALL_RE = re.compile(r"\bcomposable\s*[<(]")
DECOR_FITS_RE = re.compile(r"^[ \t]*decorFitsSystemWindows = false,\n", re.M)


def scan_balanced(text, start, open_ch, close_ch):
    depth = 0
    for i in range(start, len(text)):
        if text[i] == open_ch:
            depth += 1
        elif text[i] == close_ch:
            depth -= 1
            if depth == 0:
                return i
    return -1


def drop_composable_blocks(text, names):
    name_re = re.compile(r"\b(?:" + "|".join(map(re.escape, names)) + r")\b")
    pos = 0
    while True:
        call = COMPOSABLE_CALL_RE.search(text, pos)
        if call is None:
            return text
        paren = text.find("(", call.start())
        close_paren = scan_balanced(text, paren, "(", ")")
        brace = text.find("{", close_paren)
        if close_paren == -1 or brace == -1:
            return text
        end = scan_balanced(text, brace, "{", "}")
        if end == -1:
            return text
        if name_re.search(text[call.start() : end + 1]):
            start = text.rfind("\n", 0, call.start()) + 1
            text = text[:start] + text[end + 1 :]
            pos = start
        else:
            pos = end + 1


def drop_function(text, name):
    m = re.search(
        rf"^\s*(?:private |internal |override |suspend )*fun {re.escape(name)}\s*\(",
        text,
        re.M,
    )
    if not m:
        return text
    brace = text.find("{", m.end())
    end = scan_balanced(text, brace, "{", "}") if brace != -1 else -1
    if end == -1:
        return text
    fun_pos = text.index("fun", m.start(), m.end())
    start = text.rfind("\n", 0, fun_pos) + 1
    return text[:start] + text[end + 1 :].lstrip("\n")


removed = 0
for rel in DROP_DIRS:
    p = ROOT / rel
    if p.is_dir():
        shutil.rmtree(p)
        removed += 1
for rel in DROP_FILES:
    p = ROOT / rel
    if p.exists():
        p.unlink()
        removed += 1

# Strip routes for dropped screens from NavigationBuilder.kt
nav = ROOT / "ui/screens/NavigationBuilder.kt"
if nav.exists():
    nav.write_text(drop_composable_blocks(nav.read_text(), DROP_ROUTE_SCREENS))

# Drop Android launcher-icon restoration from App.kt
app_kt = ROOT / "App.kt"
if app_kt.exists():
    text = app_kt.read_text()
    text = re.sub(
        r"^\s*@Inject\n\s*lateinit var restoreLauncherEntry: RestoreLauncherEntryUseCase\n\n?",
        "",
        text,
        flags=re.M,
    )
    text = re.sub(r"^\s*initializeLauncherEntry\(\)\n", "", text, flags=re.M)
    app_kt.write_text(drop_function(text, "initializeLauncherEntry"))

# Single-pass tree rewrites across all remaining Kotlin files
for path in ROOT.rglob("*.kt"):
    text = path.read_text()
    new = DROP_IMPORT_RE.sub("", text)
    new = COMPANION_IMPORT_RE.sub(r"import \1.Companion.\2", new)
    new = DECOR_FITS_RE.sub("", new)
    new = new.replace(
        "import androidx.compose.foundation.isSystemInDarkTheme",
        "import moe.rukamori.archivetune.utils.isSystemInDarkTheme",
    )
    if new != text:
        path.write_text(new)

print(f"narrow: dropped {removed} Android-only subsystem entries")
