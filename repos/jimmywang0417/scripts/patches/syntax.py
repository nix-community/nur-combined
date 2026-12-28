"""Structural anchors for reviewed, single-file edits. No upstream code is run."""

from collections import defaultdict
from difflib import SequenceMatcher
from functools import lru_cache
import json
from pathlib import Path

from tree_sitter import Language, Parser
import tree_sitter_bash
import tree_sitter_c
import tree_sitter_rust
import tree_sitter_typescript

LANG = {
    ".rs": tree_sitter_rust.language, ".c": tree_sitter_c.language,
    ".ts": tree_sitter_typescript.language_typescript,
    ".tsx": tree_sitter_typescript.language_tsx,
    "PKGBUILD": tree_sitter_bash.language,
}
FUNCTIONS = {"function_item", "function_definition", "function_declaration", "method_definition"}
IDS = {"identifier", "field_identifier", "property_identifier", "shorthand_property_identifier"}


class Refuse(ValueError):
    """A necessary precondition for automatic acceptance was not met."""


def require(condition, message):
    if not condition:
        raise Refuse(message)


def one(values, label):
    matches = list(values)
    require(len(matches) == 1, f"{label}: expected one match, got {len(matches)}")
    return matches[0]


def walk(node):
    stack = [node]
    while stack:
        child = stack.pop()
        yield child
        stack.extend(reversed(child.named_children))


def spelling(node):
    return node.text.decode()


def unique_json(pairs):
    require(len(dict(pairs)) == len(pairs), "duplicate JSON key")
    return dict(pairs)


@lru_cache(maxsize=36)
def parse(path, source):
    if path.endswith(".json"):
        json.loads(source, object_pairs_hook=unique_json)
        return None
    parser = Parser(Language(LANG[Path(path).suffix or path]()))
    if path == "tests/components/GeneralSection.trayStyle.test.tsx":
        # The TSX grammar cannot parse Vitest's dynamic import type here.
        # Keep byte offsets stable. The original TSX is also run in Vitest.
        expr = 'typeof import("@/lib/platform")'
        source = source.replace(expr, "unknown".ljust(len(expr)))
    root = parser.parse(source.encode()).root_node
    if root.has_error:
        bad = next(n for n in walk(root) if n.has_error and not any(
            c.has_error for c in n.named_children))
        raise Refuse(f"{path}:{bad.start_point.row + 1}: invalid syntax ({bad.type})")
    return root


def functions(root):
    for node in walk(root):
        if node.type not in FUNCTIONS:
            continue
        name = node.child_by_field_name("name")
        if node.type == "function_definition" and name is None:  # C
            name = node.child_by_field_name("declarator")
            while name is not None and name.type != "identifier":
                name = name.child_by_field_name("declarator")
        if name is not None:
            yield spelling(name), node


def function(root, label):
    return one((n for name, n in functions(root) if name == label), label)


def tokens(node):
    stack = [node]
    while stack:
        part = stack.pop()
        if part.type.endswith("comment"):
            continue
        if part.child_count == 0:
            yield part.type, spelling(part)
        else:
            stack.extend(reversed(part.children))


def shape(node):
    return tuple((kind, None if kind in IDS else value) for kind, value in tokens(node))


def bindings(before, after):
    """Require a consistent one-to-one mapping across declarations and uses.

    Handle uniquely typed parameter reordering and additions separately. Reject
    shadowing/overloads when their references no longer agree.
    """
    left = before.child_by_field_name("body")
    right = after.child_by_field_name("body")
    require(left is not None and right is not None and shape(left) == shape(right),
            "body changed during symbol migration")
    refs, inverse = defaultdict(set), defaultdict(set)
    for (kind, x), (_, y) in zip(tokens(left), tokens(right), strict=True):
        if kind in IDS:
            refs[x].add(y)
            inverse[y].add(x)
    require(all(len(s) == 1 for s in (*refs.values(), *inverse.values())),
            "ambiguous symbol references")
    names = {x: next(iter(s)) for x, s in refs.items()}
    a, b = (n.child_by_field_name("parameters") for n in (before, after))
    if a is not None and b is not None:
        for param in a.named_children:
            key = param.child_by_field_name("pattern")
            if key is None or spelling(key) not in names:
                continue
            dest = names[spelling(key)]
            require(any(shape(p) == shape(param) and p.child_by_field_name("pattern")
                        and spelling(p.child_by_field_name("pattern")) == dest
                        for p in b.named_children), "parameter type or binding changed")
    return {k: v for k, v in names.items() if k != v}


def owner(fn):
    node = fn.parent
    while node is not None:
        if node.type in ("impl_item", "mod_item", "class_declaration"):
            def key(field):
                value = node.child_by_field_name(field)
                return spelling(value) if value else None
            return node.type, key("type"), key("trait"), key("name")
        node = node.parent
    return None


def counterpart(name, old, root):
    pool = list(functions(root))
    same = [n for label, n in pool if label == name]
    if same:
        if len(same) > 1:
            same = [n for n in same if owner(n) == owner(old)]
        return one(same, name)
    body = old.child_by_field_name("body")
    require(body is not None, "missing body")
    return one((n for _, n in pool if n.child_by_field_name("body")
                and shape(n.child_by_field_name("body")) == shape(body)), "renamed " + name)


def remap(path, chunk, names):
    if not names:
        return chunk
    # Only identifiers from the parsed fragment are rewritten. Comments and
    # strings are deliberately opaque. The assembled result is parsed again.
    parser = Parser(Language(LANG[Path(path).suffix or path]()))
    data = chunk.encode()
    for n in reversed(list(walk(parser.parse(data).root_node))):
        if n.type in IDS and spelling(n) in names:
            data = data[:n.start_byte] + names[spelling(n)].encode() + data[n.end_byte:]
    return data.decode()


def port(path, original, patched, target, symbols=False):
    """Relocate edits inside matched functions or at unique surrounding lines."""
    if original == target:
        return patched
    old, new = parse(path, original), parse(path, target)
    scopes = list(functions(old)) if old else []
    a, b, c = (s.splitlines(keepends=True) for s in (original, patched, target))
    edits = []
    for op, i, j, p, q in SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if op == "equal":
            continue
        start, stop, names = 0, len(c), {}
        inside = [(name, fn) for name, fn in scopes
                  if fn.start_point.row < i and j <= fn.end_point.row]
        if inside:
            name, fn = min(inside, key=lambda x: x[1].end_byte - x[1].start_byte)
            dest = counterpart(name, fn, new)
            start, stop = dest.start_point.row, dest.end_point.row + 1
            if symbols:
                names = bindings(fn, dest)
        def key(line):
            return line.strip()
        choices = list(range(start, stop - (j - i) + 1))
        # Prefer the removed text. For insertions require a nonblank anchor.
        offsets = list(range(i, j)) + [k for d in range(1, 7) for k in (i-d, j+d-1)]
        anchored = False
        for idx in offsets:
            if idx < 0 or idx >= len(a):
                continue
            expected = key(remap(path, a[idx], names))
            required = i <= idx < j
            if not required and (not expected or expected in ("{", "}", "};")):
                continue
            matches = [k for k in choices if 0 <= k+idx-i < len(c)
                       and key(c[k+idx-i]) == expected]
            if required or matches:
                choices = matches
                anchored |= bool(expected)
            if anchored and len(choices) == 1 and idx >= j-1:
                break
        require(anchored, f"{path}: no anchor")
        pos = one(choices, f"{path}:{i+1}")
        edits.append((pos, pos+j-i, remap(path, "".join(b[p:q]), names)))
    limit = len(c)+1
    for i, j, fragment in sorted(edits, reverse=True):
        require(j <= limit and i < limit, "overlapping edits")
        c[i:j] = [fragment]
        limit = i
    return "".join(c)
