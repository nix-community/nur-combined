"""Build the translated pages from the English pages and translations/*.txt.

Run from the repository root:
  python tools/build_translations.py extract   add new English text to translations/en.txt
  python tools/build_translations.py           build every language

en.txt holds "number | text"; "= | text" marks text that stays in English.
<1>...</1> and <2/> stand for the page's own tags, so markup is never translated.
"""
import html
import json
import re
import sys
from collections import Counter
from html.parser import HTMLParser
from pathlib import Path

LANGUAGES = {
    "en": ("en", "English"), "fa": ("fa", "فارسی"), "es": ("es", "Español"), "fr": ("fr", "Français"),
    "de": ("de", "Deutsch"), "pt": ("pt-BR", "Português (Brasil)"), "ar": ("ar", "العربية"), "zh": ("zh-Hans", "简体中文"),
}
RIGHT_TO_LEFT = {"fa", "ar"}
# Google Fonts has no design for these scripts here and is blocked in some countries.
WITHOUT_GOOGLE_FONTS = {"fa", "ar", "zh"}
SITE = json.loads(Path("translations/site.json").read_text(encoding="utf-8"))
ROOT = Path(SITE["root"])
VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}
OPAQUE = {"script", "style", "svg", "pre", "noscript", *SITE.get("opaque_tags", [])}
FIXED = {"code", "kbd", "samp"}
META = {"description", "og:title", "og:description", "og:image:alt", "twitter:title", "twitter:description", "twitter:image:alt"}
ATTRIBUTES = {"alt", "aria-label", "title", "placeholder", *SITE.get("attributes", [])}
MARK = re.compile(r"(</?\d+/?>)")
JS_TEXT = re.compile(r"""\btr\(\s*(['"`])((?:\\.|(?!\1).)*)\1""", re.S)
MENU = re.compile(r"(<!-- languages -->).*?(<!-- /languages -->)", re.S)
LINKS = re.compile(r"(<!-- hreflang -->).*?(<!-- /hreflang -->)", re.S)


class Node:
    def __init__(self, tag="", raw="", attrs=()):
        self.tag, self.raw, self.attrs = tag, raw, dict(attrs)
        self.children, self.end = [], ""

    def opaque(self):
        return self.tag in OPAQUE or self.attrs.get("translate") == "no"

    def text(self):
        return "".join(child if isinstance(child, str) else child.text() for child in self.children if not is_comment(child))


def is_comment(child):
    return isinstance(child, str) and child.startswith("<!")


def has_words(text):
    return re.search(r"[^\W\d_]{2}", html.unescape(text)) is not None


class Page(HTMLParser):
    def __init__(self, source):
        super().__init__(convert_charrefs=False)
        self.root = Node()
        self.stack = [self.root]
        self.feed(source)
        self.close()

    def add(self, item):
        self.stack[-1].children.append(item)

    def handle_starttag(self, tag, attrs):
        node = Node(tag, self.get_starttag_text(), attrs)
        self.add(node)
        if tag not in VOID:
            self.stack.append(node)

    def handle_startendtag(self, tag, attrs):
        self.add(Node(tag, self.get_starttag_text(), attrs))

    def handle_endtag(self, tag):
        while self.stack[-1].tag != tag:
            if len(self.stack) == 1:
                raise SystemExit(f"</{tag}> at line {self.getpos()[0]} closes nothing")
            self.stack.pop()
        node = self.stack.pop()
        node.end = f"</{re.match(r'<([^\s/>]+)', node.raw)[1]}>"

    def handle_data(self, data): self.add(data)
    def handle_entityref(self, name): self.add(f"&{name};")
    def handle_charref(self, name): self.add(f"&#{name};")
    def handle_comment(self, data): self.add(f"<!--{data}-->")
    def handle_decl(self, decl): self.add(f"<!{decl}>")


class Renderer:
    """Writes a page back out, passing each piece of English text through `translate`."""

    def __init__(self, translate, open_tag=lambda raw: raw):
        self.translate, self.open_tag = translate, open_tag

    def start(self, node):
        raw = node.raw
        for name, value in node.attrs.items():
            wanted = name in ATTRIBUTES or (name == "content" and (node.attrs.get("name") or node.attrs.get("property")) in META)
            if wanted and value and has_words(value) and node.attrs.get("translate") != "no":
                new = html.escape(self.translate(value), quote=True)
                raw = re.sub(rf'(\s{re.escape(name)}=)("[^"]*"|\'[^\']*\')', lambda found: f'{found[1]}"{new}"', raw, count=1)
        return self.open_tag(raw)

    def node(self, node):
        if isinstance(node, str):
            return node
        if node.opaque():
            return self.start(node) + "".join(map(self.verbatim, node.children)) + node.end
        own_text = "".join(child for child in node.children if isinstance(child, str) and not is_comment(child))
        body = self.segment(node) if has_words(own_text) and node.tag not in FIXED else "".join(map(self.node, node.children))
        return self.start(node) + body + node.end

    def verbatim(self, node):
        return node if isinstance(node, str) else self.open_tag(node.raw) + "".join(map(self.verbatim, node.children)) + node.end

    def segment(self, node):
        parts, fixed = {}, []

        def mark(child):
            if isinstance(child, str):
                return "" if is_comment(child) else html.unescape(child)
            number = len(parts) + 1
            if child.opaque() or not child.text().strip():
                parts[number] = (self.node(child), "")
                return f"<{number}/>"
            parts[number] = (self.start(child), child.end)
            inner = "".join(map(mark, child.children))
            if child.tag in FIXED:
                fixed.append(f"<{number}>{inner}</{number}>")
            return f"<{number}>{inner}</{number}>"

        whole = "".join(map(mark, node.children))
        english = re.sub(r"[ \t\r\n]+", " ", whole).strip(" ")
        text = self.translate(english)
        if Counter(MARK.findall(text)) != Counter(MARK.findall(english)):
            raise SystemExit(f"tags differ:\n  {english}\n  {text}")
        for code in fixed:
            if re.sub(r"\s+", " ", code) not in text:
                raise SystemExit(f"a command or key changed: {code}\n  {text}")

        def restore(piece):
            found = re.fullmatch(r"<(/?)(\d+)/?>", piece)
            return parts[int(found[2])][1 if found[1] else 0] if found else html.escape(piece, quote=False)

        lead, tail = re.match(r"\s*", whole)[0], re.search(r"\s*$", whole)[0]
        return lead + "".join(map(restore, MARK.split(text))) + tail


def plain(node):
    return node if isinstance(node, str) else node.raw + "".join(map(plain, node.children)) + node.end


def js_strings():
    """Text in tr('...') calls, plus the values of the property names listed under "script_keys"."""
    def unescape(text):
        text = re.sub(r"\\u([0-9a-fA-F]{4})", lambda found: chr(int(found[1], 16)), text)
        return re.sub(r"\\(['\"`\\])", r"\1", text)

    for name in SITE.get("scripts", []):
        for match in JS_TEXT.finditer((ROOT / name).read_text(encoding="utf-8")):
            yield unescape(match[2]).strip()
    for name, keys in SITE.get("script_keys", {}).items():
        pattern = rf"""\b(?:{'|'.join(keys)})["']?:\s*(['"`])((?:\\.|(?!\1).)*)\1"""
        for match in re.finditer(pattern, (ROOT / name).read_text(encoding="utf-8")):
            if has_words(match[2]):
                yield unescape(match[2]).strip()


def read_entries(path):
    entries = []
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if line.strip():
            key, separator, value = line.partition(" | ")
            if not separator:
                raise SystemExit(f"{path}:{number}: expected 'number | text'")
            entries.append((key.strip(), value.strip(" ")))
    return entries


def extract():
    path = Path("translations/en.txt")
    entries = read_entries(path) if path.exists() else []
    known = {text for _, text in entries}
    found = []

    def collect(text):
        found.append(text)
        return text

    for name in SITE["pages"]:
        source = (ROOT / name).read_text(encoding="utf-8")
        tree = Page(source).root
        if plain(tree) != source:
            raise SystemExit(f"{name}: markup would not survive a rebuild")
        Renderer(collect).node(tree)
    new = [text for text in dict.fromkeys([*found, *js_strings()]) if text not in known]
    last = max((int(key) for key, _ in entries if key != "="), default=0)
    entries += [(str(last + offset), text) for offset, text in enumerate(new, 1)]
    path.write_text("".join(f"{key} | {text}\n" for key, text in entries), encoding="utf-8", newline="\n")
    print(f"{len(new)} new strings, {len(entries)} in total")


def translator(language):
    english = read_entries(Path("translations/en.txt"))
    translated = read_entries(Path(f"translations/{language}.txt"))
    entries = dict(translated)
    wanted = [key for key, _ in english if key != "="]
    if len(entries) != len(translated) or set(entries) != set(wanted):
        raise SystemExit(f"{language}: missing {sorted(set(wanted) - set(entries), key=int)}, unknown {sorted(set(entries) - set(wanted))}")
    table = {text: text if key == "=" else entries[key] for key, text in english}

    def translate(text):
        if text not in table:
            raise SystemExit(f"not in en.txt, run extract: {text}")
        return table[text]

    return translate


def page_url(language, name):
    return SITE["url"] + ("" if language == "en" else f"{language}/") + ("" if name == "index.html" else name)


def language_blocks(page, current, name):
    links = "".join(f'\n  <link rel="alternate" hreflang="{tag}" href="{page_url(code, name)}">' for code, (tag, _) in LANGUAGES.items())
    links += f'\n  <link rel="alternate" hreflang="x-default" href="{page_url("en", name)}">\n  '
    up, items = "" if current == "en" else "../", ""
    for code, (tag, label) in LANGUAGES.items():
        target = up + ("" if code == "en" else f"{code}/") + ("" if name == "index.html" else name)
        here = ' aria-current="true"' if code == current else ""
        items += f'<li><a href="{target or "./"}" lang="{tag}" hreflang="{tag}"{here}>{label}</a></li>'
    globe = '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c5 5 5 12 0 17M12 3.5c-5 5-5 12 0 17"/></svg>'
    menu = f'<details class="lang" translate="no"><summary aria-label="Language: {LANGUAGES[current][1]}">{globe}<span class="lang-name">{LANGUAGES[current][1]}</span></summary><ul>{items}</ul></details>'
    for pattern, block in ((LINKS, links), (MENU, menu)):
        if not pattern.search(page):
            raise SystemExit(f"{name}: {pattern.pattern} not found")
        page = pattern.sub(lambda found: found[1] + block + found[2], page)
    return page


def relocate(raw):
    """Point relative URLs one folder up; links between translated pages stay in the same language."""
    def fix(url):
        local = re.split(r"[?#]", url)[0]
        if not local or local in SITE["pages"] or local == "./" or re.match(r"[a-zA-Z][\w+.-]*:|/", url):
            return url
        return "../" + url.removeprefix("./")

    raw = re.sub(r'(\s(?:src|href|poster|data-(?:[\w-]+-)?src)=")([^"]*)"', lambda found: f'{found[1]}{fix(found[2])}"', raw)
    raw = re.sub(r"(url\(['\"]?)([^'\")]+)", lambda found: found[1] + fix(found[2]), raw)
    return re.sub(r'(\ssrcset=")([^"]*)"', lambda found: found[1] + ", ".join(fix(item.strip()) for item in found[2].split(",")) + '"', raw)


def build(source, language, name, translate):
    page = Renderer(translate, relocate).node(Page(source).root)
    tag = LANGUAGES[language][0]
    direction = ' dir="rtl"' if language in RIGHT_TO_LEFT else ""
    page, count = re.subn(r'(<html[^>]*?) lang="en"', rf'\1 lang="{tag}"{direction}', page, count=1)
    if count != 1:
        raise SystemExit(f'{name}: <html lang="en"> not found')
    if language in WITHOUT_GOOGLE_FONTS:
        page = re.sub(r"[ \t]*<link\b[^>]*https://fonts\.[^>]*>\r?\n?", "", page)
    own, english = page_url(language, name), page_url("en", name)
    page = re.sub(rf'((?:rel="canonical" href|property="og:url" content)=")(?:{re.escape(english)})"', rf'\1{own}"', page)
    table = {text: translate(text) for text in js_strings()}
    if table:
        data = json.dumps(table, ensure_ascii=False, indent=1).replace("</", "<\\/")
        page = re.sub(r'([ \t]*)(<script src="\.\./i18n\.js")', lambda found: f'{found[1]}<script type="application/json" id="js-text">{data}</script>\n{found[1]}{found[2]}', page, count=1)
    return language_blocks(page, language, name)


def main():
    if sys.argv[1:] == ["extract"]:
        return extract()
    for name in SITE["pages"]:
        path = ROOT / name
        source = path.read_text(encoding="utf-8")
        path.write_text(language_blocks(source, "en", name), encoding="utf-8", newline="\n")
    for language in LANGUAGES:
        if language == "en" or (sys.argv[1:] and language not in sys.argv[1:]):
            continue
        translate = translator(language)
        for name in SITE["pages"]:
            target = ROOT / language / name
            target.parent.mkdir(exist_ok=True)
            source = (ROOT / name).read_text(encoding="utf-8")
            target.write_text(build(source, language, name, translate), encoding="utf-8", newline="\n")
        print("built", language)


if __name__ == "__main__":
    main()
