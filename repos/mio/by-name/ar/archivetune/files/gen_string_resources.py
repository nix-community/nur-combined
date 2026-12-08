#!/usr/bin/env python3
"""Generate android-stubs R.kt and Compose resource lookup tables from Android res/."""
import glob
import html
import os
import re
import sys

root = sys.argv[1] if len(sys.argv) > 1 else "."
res_dir = os.path.join(root, "app/src/main/res")
stubs_kotlin = os.path.join(root, "android-stubs/src/main/kotlin")

STRING_RE = re.compile(r'<string\s+name="([^"]+)"[^>]*>(.*?)</string>', re.S)
PLURAL_RE = re.compile(r'<plurals\s+name="([^"]+)"\s*>(.*?)</plurals>', re.S)
PLURAL_ITEM_RE = re.compile(r'<item\s+quantity="([^"]+)"[^>]*>(.*?)</item>', re.S)
ANDROID_ESCAPE_RE = re.compile(r"\\([\\'\"nt])")
ANDROID_ESCAPES = {"\\": "\\", "'": "'", '"': '"', "n": "\n", "t": "\t"}


def decode_android_xml_string(raw):
    value = html.unescape(raw.strip())
    if len(value) >= 2 and value[0] == '"' and value[-1] == '"':
        value = value[1:-1]
    return ANDROID_ESCAPE_RE.sub(lambda m: ANDROID_ESCAPES[m.group(1)], value)


def kotlin_string(value):
    value = (
        value.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("$", "\\$")
        .replace("\r", "\\r")
        .replace("\n", "\\n")
        .replace("\t", "\\t")
    )
    return "".join(c if ord(c) < 128 else f"\\u{ord(c):04x}" for c in value)


def write_file(rel_path, content):
    full = os.path.join(stubs_kotlin, rel_path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w", encoding="utf-8") as f:
        f.write(content)


def resource_names(pattern, exts=None):
    names = set()
    for path in glob.glob(os.path.join(res_dir, pattern)):
        base = os.path.basename(path)
        if "." not in base:
            continue
        stem, ext = base.rsplit(".", 1)
        if exts is None or ext.lower() in exts:
            names.add(stem)
    return sorted(names)


strings = {}
plurals = {}
for path in sorted(glob.glob(os.path.join(res_dir, "values/*.xml"))):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    for name, value in STRING_RE.findall(text):
        strings.setdefault(name, decode_android_xml_string(value))
    for name, body in PLURAL_RE.findall(text):
        if name not in plurals:
            items = dict(PLURAL_ITEM_RE.findall(body))
            plurals[name] = (
                decode_android_xml_string(items.get("one", items.get("other", ""))),
                decode_android_xml_string(items.get("other", items.get("one", ""))),
            )

ordered_strings = sorted(strings)
ordered_plurals = sorted(plurals)
ordered_drawables = resource_names("drawable*/*", {"xml", "png", "jpg", "jpeg", "webp", "gif"})
ordered_raw = resource_names("raw/*")
ordered_fonts = resource_names("font/*")

string_ids = {n: i + 1 for i, n in enumerate(ordered_strings)}
plural_ids = {n: i + 1 for i, n in enumerate(ordered_plurals)}
drawable_ids = {n: 10001 + i for i, n in enumerate(ordered_drawables)}


def r_object(name, entries):
    body = "".join(f"        const val {k} = {v}\n" for k, v in entries)
    return f"    object {name} {{\n{body}    }}\n"


write_file(
    "moe/rukamori/archivetune/R.kt",
    "package moe.rukamori.archivetune\n\nobject R {\n"
    + r_object("string", [(n, string_ids[n]) for n in ordered_strings])
    + r_object("raw", [(n, i + 1) for i, n in enumerate(ordered_raw)])
    + r_object("font", [(n, i + 1) for i, n in enumerate(ordered_fonts)])
    + r_object("drawable", [(n, drawable_ids[n]) for n in ordered_drawables])
    + r_object("plurals", [(n, plural_ids[n]) for n in ordered_plurals])
    + "}\n",
)

write_file(
    "androidx/compose/ui/res/stringResource.kt",
    "package androidx.compose.ui.res\n\n"
    "import androidx.compose.runtime.Composable\n\n"
    "object StringResources {\n"
    "    val stringMap = mapOf<Int, String>(\n"
    + "".join(
        f'        {string_ids[n]} to "{kotlin_string(strings[n])}",\n'
        for n in ordered_strings
    )
    + "    )\n}\n\n"
    "@Composable\n"
    'fun stringResource(id: Int): String = StringResources.stringMap[id] ?: "Stub String Resource ($id)"\n\n'
    "@Composable\n"
    "fun stringResource(id: Int, vararg formatArgs: Any): String {\n"
    '    val str = StringResources.stringMap[id] ?: "Stub String Resource ($id)"\n'
    "    return try { String.format(str, *formatArgs) } catch (_: Exception) { str }\n"
    "}\n",
)

write_file(
    "androidx/compose/ui/res/DrawableResources.kt",
    "package androidx.compose.ui.res\n\n"
    "object DrawableResources {\n"
    "    val drawableMap: Map<Int, String> = mapOf(\n"
    + "".join(f'        {drawable_ids[n]} to "{n}",\n' for n in ordered_drawables)
    + "    )\n"
    "    val nameToIdMap: Map<String, Int> = drawableMap.entries.associate { (k, v) -> v to k }\n"
    "    fun getName(id: Int): String? = drawableMap[id]\n"
    "    fun getId(name: String): Int? = nameToIdMap[name]\n"
    "}\n",
)

write_file(
    "androidx/compose/ui/res/pluralStringResource.kt",
    "package androidx.compose.ui.res\n\n"
    "import androidx.compose.runtime.Composable\n\n"
    "object PluralResources {\n"
    "    val pluralMap = mapOf<Int, Pair<String, String>>(\n"
    + "".join(
        f'        {plural_ids[n]} to ("{kotlin_string(plurals[n][0])}" to "{kotlin_string(plurals[n][1])}"),\n'
        for n in ordered_plurals
    )
    + "    )\n}\n\n"
    "@Composable\n"
    "fun pluralStringResource(id: Int, count: Int): String {\n"
    '    val (one, other) = PluralResources.pluralMap[id] ?: ("" to "")\n'
    "    val template = if (count == 1) one else other\n"
    "    return try { String.format(template, count) } catch (_: Exception) { template }\n"
    "}\n\n"
    "@Composable\n"
    "fun pluralStringResource(id: Int, count: Int, vararg formatArgs: Any): String {\n"
    '    val (one, other) = PluralResources.pluralMap[id] ?: ("" to "")\n'
    "    val template = if (count == 1) one else other\n"
    "    return try { String.format(template, *formatArgs) } catch (_: Exception) { template }\n"
    "}\n",
)

print(
    f"gen_string_resources: wrote {len(ordered_strings)} strings, "
    f"{len(ordered_drawables)} drawables, {len(ordered_plurals)} plurals"
)
