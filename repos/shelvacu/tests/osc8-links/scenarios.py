"""OSC 8 scenarios. Each takes the run and its first pane, sends bytes built with the pane's model
(which updates the model as a side effect) and records checkpoints."""

import inspect
import random

import vtmodel

U = "https://example.com/"


def j(*parts):
    return b"".join(parts)


def basic(r, p):
    r.send(
        p,
        j(
            p.text("before "),
            p.link_text(U + "a", "link A"),
            p.text(" after"),
            p.newline(),
        ),
    )
    r.check("one link")
    r.send(p, j(p.text("plain line"), p.newline()))
    r.check("after another line")


def adjacent_links(r, p):
    # Link to link with no close in between, then a close.
    r.send(
        p,
        j(
            p.open(U + "a"),
            p.text("AAAA"),
            p.open(U + "b"),
            p.text("BBBB"),
            p.close(),
            p.text(" tail"),
            p.newline(),
        ),
    )
    r.check("adjacent")
    r.send(
        p,
        j(
            p.link_text(U + "c", "C"),
            p.link_text(U + "d", "D"),
            p.link_text(U + "c", "C"),
            p.newline(),
        ),
    )
    r.check("single cell links")


def stray_closes(r, p):
    # Closes with nothing open, as multiplexers send to reset state.
    r.send(
        p,
        j(
            p.close(),
            p.close(),
            p.text("x "),
            p.link_text(U + "a", "first"),
            p.close(),
            p.text(" "),
            p.link_text(U + "b", "second"),
            p.newline(),
        ),
    )
    r.check("after stray closes")
    r.send(
        p,
        j(
            p.close(),
            p.link_text(U + "c", "third"),
            p.close(),
            p.close(),
            p.text(" "),
            p.link_text(U + "d", "fourth"),
            p.newline(),
        ),
    )
    r.check("more stray closes")


def reopen_same(r, p):
    # Pagers re-send the open around style changes.
    r.send(
        p,
        j(
            p.open(U + "a"),
            p.text("red"),
            p.sgr(1),
            p.open(U + "a"),
            p.text("bold"),
            p.sgr(0),
            p.open(U + "a"),
            p.text("plain"),
            p.close(),
            p.newline(),
        ),
    )
    r.check("reopened")


def ids_and_params(r, p):
    r.send(
        p,
        j(
            p.open(U + "x", "id=1"),
            p.text("one"),
            p.close(),
            p.text(" "),
            p.open(U + "x", "id=1"),
            p.text("two"),
            p.close(),
            p.newline(),
        ),
    )
    r.send(
        p,
        j(
            p.open(U + "q?a=1&b=2;c", "foo=bar:id=z"),
            p.text("query"),
            p.close(),
            p.newline(),
        ),
    )
    r.send(
        p,
        j(p.osc8_bel(U + "bel"), p.text("bel-terminated"), p.osc8_bel(""), p.newline()),
    )
    r.check("params")


def rejected_scheme(r, p):
    # Konsole only accepts some schemes; rejected links must not desync the ones after them.
    r.send(
        p,
        j(
            p.open("ftp://example.com/x"),
            p.text("ftp"),
            p.close(),
            p.text(" "),
            p.link_text(U + "ok", "ok"),
            p.newline(),
        ),
    )
    r.check("after rejected")
    r.send(
        p,
        j(
            p.open("file://not-this-host/etc/passwd"),
            p.text("remote-file"),
            p.close(),
            p.text(" "),
            p.link_text(U + "ok2", "ok2"),
            p.newline(),
        ),
    )
    r.check("after remote file")


def link_with_spaces(r, p):
    r.send(p, j(p.link_text(U + "s", "Click here please"), p.text("!"), p.newline()))
    r.check("spaces")


def right_margin_wrap(r, p):
    r.send(
        p,
        j(
            p.text("x" * (p.cols - 6)),
            p.link_text(U + "wrap", "wrapping-link-text"),
            p.text(" after"),
            p.newline(),
        ),
    )
    r.check("wrapped link")
    r.send(
        p, j(p.text("y" * (p.cols - 4)), p.link_text(U + "edge", "EDGE"), p.newline())
    )
    r.check("link ending at right margin")
    r.send(p, j(p.link_text(U + "full", "F" * p.cols), p.text("next"), p.newline()))
    r.check("full width link")


def margin_then_controls(r, p):
    # Text up to the right margin, then sequences that must not cancel the pending wrap.
    controls = [
        ("st", p.close()),
        ("bel", b"\x1b]8;;\x07"),
        ("sgr0", b"\x1b(B\x1b[m"),
        ("cursor", b"\x1b[?25l\x1b[?25h"),
        ("title", b"\x1b]0;title\x1b\\"),
    ]
    for name, seq in controls:
        r.send(
            p,
            j(
                p.text("." * (p.cols - 4)),
                p.open(U + name),
                p.text(name[:4].ljust(4, "_")),
                p.raw(seq),
                p.close(),
                p.text("next"),
                p.newline(),
            ),
        )
    r.check("after margin controls")


def wide_chars(r, p):
    r.send(
        p,
        j(
            p.link_text(U + "w", "世界"),
            p.text(" "),
            p.link_text(U + "e", "a🔗b"),
            p.newline(),
        ),
    )
    r.check("wide")
    r.send(p, j(p.text("z" * (p.cols - 1)), p.link_text(U + "ww", "漢字"), p.newline()))
    r.check("wide wrapped")


def cursor_move_inside_link(r, p):
    # Text written after a cursor jump while the link is still open belongs to the link.
    r.send(
        p,
        j(
            p.cup(2, 5),
            p.open(U + "m"),
            p.text("first"),
            p.cup(6, 10),
            p.text("second"),
            p.close(),
            p.cup(10, 0),
            p.text("plain"),
        ),
    )
    r.check("moved while open")
    # Open, jump far away without printing, close: nothing is linked.
    r.send(
        p,
        j(
            p.cup(12, 0),
            p.open(U + "nothing"),
            p.cup(20, 70),
            p.close(),
            p.cup(14, 0),
            p.text("not linked"),
        ),
    )
    r.check("empty link")


def link_left_open(r, p):
    # A link the program never closes covers everything drawn afterwards.
    r.send(p, j(p.cup(3, 0), p.open(U + "open"), p.text("still open")))
    r.check("open link")
    r.send(p, j(p.cup(5, 0), p.text("more")))
    r.check("more under open link")
    r.send(p, j(p.close(), p.cup(7, 0), p.text("closed now")))
    r.check("closed")


def overwrite(r, p):
    r.send(p, j(p.cup(1, 0), p.link_text(U + "old", "old link text")))
    r.check("before")
    r.send(p, j(p.cup(1, 0), p.text("plain over it")))
    r.check("fully overwritten")
    r.send(
        p,
        j(
            p.cup(3, 0),
            p.link_text(U + "half", "half overwritten"),
            p.cup(3, 5),
            p.text("XXXXX"),
        ),
    )
    r.check("partly overwritten")
    r.send(
        p,
        j(
            p.cup(5, 0),
            p.link_text(U + "first", "replace me"),
            p.cup(5, 0),
            p.link_text(U + "second", "replaced!!"),
        ),
    )
    r.check("link over link")


def erases(r, p):
    for y in range(6):
        r.send(
            p,
            j(
                p.cup(y, 0),
                p.text("pre "),
                p.link_text(U + f"e{y}", f"link{y}"),
                p.text(" post"),
            ),
        )
    r.check("before erasing")
    r.send(p, j(p.cup(0, 6), p.el(0)))
    r.send(p, j(p.cup(1, 6), p.el(1)))
    r.send(p, j(p.cup(2, 0), p.el(2)))
    r.send(p, j(p.cup(3, 5), p.ech(3)))
    r.check("erased lines")
    r.send(p, j(p.cup(4, 6), p.ed(0)))
    r.check("erased below")
    r.send(p, j(p.ed(2), p.cup(0, 0), p.link_text(U + "fresh", "fresh")))
    r.check("cleared screen")


def insert_delete_chars(r, p):
    r.send(p, j(p.cup(0, 0), p.text("ab"), p.link_text(U + "i", "LINK"), p.text("cd")))
    r.send(p, j(p.cup(0, 0), p.ich(3)))
    r.check("insert before link")
    r.send(p, j(p.cup(0, 6), p.dch(1)))
    r.check("delete inside link")
    r.send(
        p,
        j(
            p.cup(1, 0),
            p.link_text(U + "j", "pushed off the end"),
            p.cup(1, 0),
            p.ich(p.cols - 5),
        ),
    )
    r.check("pushed off")


def insert_delete_lines(r, p):
    for y in range(8):
        r.send(p, j(p.cup(y, 0), p.link_text(U + f"l{y}", f"row {y}")))
    r.send(p, j(p.cup(2, 0), p.il(2)))
    r.check("inserted lines")
    r.send(p, j(p.cup(1, 0), p.dl(3)))
    r.check("deleted lines")


def scrolling(r, p):
    for i in range(p.rows + 10):
        if i % 3 == 0:
            r.send(
                p,
                j(
                    p.text(f"{i}: "),
                    p.link_text(U + f"s{i}", f"scrolled link {i}"),
                    p.newline(),
                ),
            )
        else:
            r.send(p, j(p.text(f"{i}: plain"), p.newline()))
    r.check("after scrolling")
    data = b"".join(
        j(p.text(f"fast {i} "), p.link_text(U + f"f{i}", f"fast link {i}"), p.newline())
        for i in range(60)
    )
    r.send(p, data)
    r.check("after fast scrolling")


def scroll_region(r, p):
    for y in range(p.rows):
        r.send(p, j(p.cup(y, 0), p.link_text(U + f"r{y}", f"region row {y}")))
    r.send(
        p, j(p.stbm(3, 10), p.cup(10, 0), p.newline(), p.newline(), p.text("in region"))
    )
    r.check("scrolled up in region")
    r.send(
        p,
        j(
            p.cup(3, 0),
            p.reverse_index(),
            p.reverse_index(),
            p.link_text(U + "ri", "reverse indexed"),
        ),
    )
    r.check("reverse index")
    r.send(p, p.stbm())
    r.check("region reset")


def pager(r, p):
    # less-like: full redraw, then scroll back with reverse index at the top.
    lines = [(f"line {i} ", U + f"pg{i}" if i % 2 == 0 else None) for i in range(200)]

    def draw(i):
        text, url = lines[i]
        return j(p.text(text), p.link_text(url, f"link-{i}") if url else p.text("text"))

    r.send(
        p,
        j(
            p.ed(2),
            p.cup(0, 0),
            *[j(p.cup(y, 0), draw(50 + y)) for y in range(p.rows - 1)],
            p.cup(p.rows - 1, 0),
            p.text(":"),
        ),
    )
    r.check("page")
    for k in range(5):
        r.send(
            p,
            j(
                p.cup(p.rows - 1, 0),
                p.el(2),
                p.cup(0, 0),
                p.reverse_index(),
                draw(49 - k),
                p.cup(p.rows - 1, 0),
                p.text(":"),
            ),
        )
    r.check("scrolled back")
    for k in range(8):
        r.send(
            p,
            j(
                p.cup(p.rows - 1, 0),
                p.el(2),
                p.newline(),
                p.cr(),
                p.cup(p.rows - 2, 0),
                draw(50 + p.rows - 1 - 5 + k),
                p.cup(p.rows - 1, 0),
                p.text(":"),
            ),
        )
    r.check("scrolled forward")


class Ink:
    """Redraws a dynamic region below static output the way Ink (Claude Code) does."""

    def __init__(self, r, p):
        self.r, self.p, self.height = r, p, 0

    def erase(self):
        p = self.p
        out = b""
        for i in range(self.height):
            out += p.el(2) + (p.cuu(1) if i < self.height - 1 else b"")
        out += p.cr()
        self.height = 0
        return out

    def line(self, segs):
        p = self.p
        out = b""
        for text, url in segs:
            out += p.link_text(url, text) if url else p.text(text)
        return out

    def frame(self, lines, static=()):
        p = self.p
        out = self.erase()
        for segs in static:
            out += self.line(segs) + p.newline()
        for i, segs in enumerate(lines):
            out += self.line(segs)
            if i < len(lines) - 1:
                out += p.newline()
        self.height = len(lines)
        self.r.send(p, out)


def ink_like(r, p):
    ink = Ink(r, p)
    prompt = [
        [("─" * 40, None)],
        [("> ", None), ("type here", None)],
        [("? for shortcuts", None)],
    ]
    ink.frame([[("Thinking", None)]] + prompt)
    r.check("prompt")
    ink.frame(
        [
            [
                ("See ", None),
                ("the docs", U + "docs"),
                (" and ", None),
                ("PR #1", U + "pr/1"),
            ]
        ]
        + prompt
    )
    r.check("links in dynamic area")
    for i in range(6):
        ink.frame(
            [[("Status: step %d " % i, None), ("details", U + f"d{i}")]] + prompt,
            static=[[(f"Done {i}: ", None), ("result", U + f"res{i}"), (" ok", None)]],
        )
    r.check("static output scrolled above")
    for i in range(10):
        ink.frame(
            [
                [("spinner %s" % "|/-\\"[i % 4], None)],
                [("see ", None), ("this link", U + "steady")],
            ]
            + prompt
        )
    r.check("only spinner changes")
    ink.frame([[("see ", None), ("this link", U + "steady")]] + prompt[:2])
    r.check("shrunk")


def only_link_changes(r, p):
    # Frames where the last changed cell is inside a link and the cursor then goes elsewhere.
    r.send(
        p,
        j(
            *[
                j(p.cup(y, 0), p.text(f"row {y:2} filler text that is not a link"))
                for y in range(p.rows)
            ]
        ),
    )
    r.send(p, j(p.cup(4, 0), p.link_text(U + "v1", "version 1"), p.cup(p.rows - 1, 0)))
    r.check("link drawn, cursor at bottom")
    for v in range(2, 6):
        r.send(
            p,
            j(
                p.cup(4, 8),
                p.open(U + f"v{v}"),
                p.text(str(v)),
                p.close(),
                p.cup(p.rows - 1, 30),
            ),
        )
        r.check(f"one linked cell changed ({v})")
    r.send(
        p, j(p.cup(4, 0), p.open(U + "v9"), p.text("version 9"), p.close(), p.cup(0, 0))
    )
    r.check("whole link url changed, cursor at top")
    r.send(
        p,
        j(
            p.cup(10, 3),
            p.link_text(U + "mid", "mid"),
            p.cup(10, 70),
            p.link_text(U + "far", "far"),
            p.cup(2, 2),
        ),
    )
    r.check("two links on a row")


def url_change_same_text(r, p):
    r.send(p, j(p.cup(2, 2), p.link_text(U + "one", "same text")))
    r.check("one")
    r.send(p, j(p.cup(2, 2), p.link_text(U + "two", "same text")))
    r.check("url changed")
    r.send(p, j(p.cup(2, 2), p.text("same text")))
    r.check("link removed, text same")
    r.send(p, j(p.cup(2, 2), p.link_text(U + "three", "same text")))
    r.check("link back")


def save_restore(r, p):
    r.send(
        p,
        j(
            p.cup(5, 5),
            p.open(U + "sr"),
            p.text("ab"),
            p.save_cursor(),
            p.cup(0, 0),
            p.text("cd"),
            p.restore_cursor(),
            p.text("ef"),
            p.close(),
        ),
    )
    r.check("save/restore inside link")


def tmux_windows(r, p):
    r.send(
        p,
        j(
            p.text("window one "),
            p.link_text(U + "w1", "link in window one"),
            p.newline(),
        ),
    )
    r.check("window one")
    q = r.new_window()
    r.send(
        q,
        j(
            q.cup(8, 0),
            q.text("window two "),
            q.link_text(U + "w2", "link in window two"),
            q.newline(),
        ),
    )
    r.check("window two")
    for _ in range(3):
        r.select_window(0)
        r.check("back to one")
        r.select_window(1)
        r.check("back to two")
    # Updates in the hidden window, then switch.
    r.send(p, j(p.cup(10, 0), p.link_text(U + "hidden", "drawn while hidden")))
    r.select_window(0)
    r.check("hidden updates shown")


def tmux_split(r, p):
    q = r.split(p)
    for y in range(0, 10, 2):
        r.send(p, j(p.cup(y, 0), p.link_text(U + f"L{y}", f"left {y}"), p.text(" x")))
        r.send(
            q, j(q.cup(y + 1, 0), q.text("y "), q.link_text(U + f"R{y}", f"right {y}"))
        )
    r.check("split")
    r.send(
        p,
        j(
            p.cup(12, 0),
            p.link_text(U + "long", "a link that runs to the pane edge and wraps"),
        ),
    )
    r.check("wrapped in left pane")
    for i in range(p.rows):
        r.send(q, j(q.link_text(U + f"rs{i}", f"r{i}"), q.newline()))
    r.check("right pane scrolled")


def tmux_status_and_clear(r, p):
    r.require_tmux()
    r.send(p, j(p.link_text(U + "c", "before clear"), p.newline()))
    r.tmux("clear-history")
    r.send(p, j(p.ed(2), p.cup(0, 0), p.link_text(U + "d", "after clear")))
    r.check("cleared")
    r.tmux("refresh-client")
    r.check("refreshed")


def random_scenario(seed):
    def fn(r, p):
        rnd = random.Random(seed)
        words = [
            "alpha",
            "beta",
            "gamma",
            "delta",
            "x",
            "longer-word-here",
            "世界",
            "end",
        ]
        urls = [U + f"r{seed}-{i}" for i in range(6)]
        steps = 40
        for step in range(steps):
            out = b""
            for _ in range(rnd.randint(1, 8)):
                op = rnd.random()
                if p.pending_wrap and 0.4 <= op < 0.95:
                    # Terminals disagree on which controls cancel a pending wrap.
                    out += p.cr()
                if p.grid[p.y][p.x] == vtmodel.CONT:
                    # ...and on what writing or erasing from the right half of a wide character does.
                    out += p.cub(1)
                if op < 0.25:
                    out += p.link_text(rnd.choice(urls), rnd.choice(words))
                elif op < 0.4:
                    out += p.text(rnd.choice(words) + " ")
                elif op < 0.55:
                    y, x = rnd.randrange(p.rows), rnd.randrange(p.cols)
                    if p.grid[y][x] == vtmodel.CONT:
                        x -= 1
                    out += p.cup(y, x)
                elif op < 0.6:
                    out += p.newline()
                elif op < 0.65:
                    out += p.el(rnd.choice([0, 1, 2]))
                elif op < 0.67:
                    out += p.ed(rnd.choice([0, 1]))
                elif op < 0.7:
                    out += p.ech(rnd.randint(1, 10))
                elif op < 0.76 and any(c == vtmodel.CONT for c in p.grid[p.y]):
                    # Terminals split wide characters shifted by ICH/DCH differently.
                    pass
                elif op < 0.73:
                    out += p.ich(rnd.randint(1, 5))
                elif op < 0.76:
                    out += p.dch(rnd.randint(1, 5))
                elif op < 0.79:
                    out += (
                        p.il(rnd.randint(1, 3))
                        if rnd.random() < 0.5
                        else p.dl(rnd.randint(1, 3))
                    )
                elif op < 0.82:
                    out += p.reverse_index()
                elif op < 0.87:
                    out += p.open(rnd.choice(urls))
                elif op < 0.92:
                    out += p.close()
                elif op < 0.95:
                    out += p.sgr(rnd.choice([0, 1, 4, 7, 31, 42]))
                else:
                    # a short burst of scrolling output
                    for _ in range(rnd.randint(1, 4)):
                        out += (
                            p.cup(p.rows - 1, 0)
                            + p.newline()
                            + p.link_text(rnd.choice(urls), rnd.choice(words))
                        )
            r.send(p, out)
            if step % 5 == 4:
                r.check(f"step {step}")
        r.send(p, p.close())
        r.check("end")

    return fn


def all_scenarios(nfuzz, start=0):
    named = {
        name: fn
        for name, fn in globals().items()
        if inspect.isfunction(fn)
        and getattr(fn, "__module__", None) == __name__
        and fn.__code__.co_varnames[:2] == ("r", "p")
    }
    for i in range(start, start + nfuzz):
        named[f"fuzz{i:03}"] = random_scenario(i)
    return named
