"""Reference model of the VT subset the scenarios emit, tracking the OSC 8 link of every cell.

A cell takes the link that is open when a character is written into it. Erasing, scrolling in
blank lines and shifting blanks in all produce unlinked blank cells.
"""

import unicodedata

WIDE = set("世界漢字🔗😀")


def char_width(ch):
    if ch in WIDE:
        return 2
    if unicodedata.east_asian_width(ch) in ("W", "F"):
        raise ValueError(f"unexpected wide char {ch!r}; add it to WIDE")
    return 1


BLANK = (" ", None)
# The right half of a wide character.
CONT = ("", None)


class Screen:
    def __init__(self, rows, cols):
        self.rows = rows
        self.cols = cols
        self.reset()

    def reset(self):
        self.grid = [[BLANK] * self.cols for _ in range(self.rows)]
        self.x = 0
        self.y = 0
        self.pending_wrap = False
        self.link = None
        self.top = 0
        self.bottom = self.rows - 1

    # --- primitives, each also returns the bytes that perform it ---

    def _blank_row(self):
        return [BLANK] * self.cols

    def _scroll_up(self, top, bottom, n=1):
        for _ in range(n):
            del self.grid[top]
            self.grid.insert(bottom, self._blank_row())

    def _scroll_down(self, top, bottom, n=1):
        for _ in range(n):
            del self.grid[bottom]
            self.grid.insert(top, self._blank_row())

    def _clear_wide(self, y, x):
        """Writing over either half of a wide character blanks the other half."""
        row = self.grid[y]
        if row[x] == CONT:
            if x > 0:
                row[x - 1] = BLANK
        elif x + 1 < self.cols and row[x + 1] == CONT:
            row[x + 1] = BLANK
        row[x] = BLANK

    def text(self, s):
        for ch in s:
            w = char_width(ch)
            if self.pending_wrap or self.x + w > self.cols:
                if self.pending_wrap or w == 2:
                    self.x = 0
                    self.linefeed()
            self.pending_wrap = False
            for i in range(w):
                self._clear_wide(self.y, self.x + i)
            self.grid[self.y][self.x] = (ch, self.link)
            if w == 2:
                self.grid[self.y][self.x + 1] = CONT
            if self.x + w >= self.cols:
                self.x = self.cols - 1
                self.pending_wrap = True
            else:
                self.x += w
        return s.encode()

    def linefeed(self):
        if self.y == self.bottom:
            self._scroll_up(self.top, self.bottom)
        elif self.y < self.rows - 1:
            self.y += 1
        self.pending_wrap = False
        return b"\n"

    def cr(self):
        self.x = 0
        self.pending_wrap = False
        return b"\r"

    def newline(self):
        return self.cr() + self.linefeed()

    def reverse_index(self):
        if self.y == self.top:
            self._scroll_down(self.top, self.bottom)
        elif self.y > 0:
            self.y -= 1
        self.pending_wrap = False
        return b"\x1bM"

    def cup(self, y, x):
        self.y = max(0, min(self.rows - 1, y))
        self.x = max(0, min(self.cols - 1, x))
        self.pending_wrap = False
        return f"\x1b[{y + 1};{x + 1}H".encode()

    def cuu(self, n):
        self.y = max(self.top if self.y >= self.top else 0, self.y - n)
        self.pending_wrap = False
        return f"\x1b[{n}A".encode()

    def cud(self, n):
        self.y = min(
            self.bottom if self.y <= self.bottom else self.rows - 1, self.y + n
        )
        self.pending_wrap = False
        return f"\x1b[{n}B".encode()

    def cuf(self, n):
        self.x = min(self.cols - 1, self.x + n)
        self.pending_wrap = False
        return f"\x1b[{n}C".encode()

    def cub(self, n):
        self.x = max(0, self.x - n)
        self.pending_wrap = False
        return f"\x1b[{n}D".encode()

    def _erase(self, y, x0, x1):
        row = self.grid[y]
        if x0 > 0 and row[x0] == CONT:
            row[x0 - 1] = BLANK
        if x1 + 1 < self.cols and row[x1 + 1] == CONT:
            row[x1 + 1] = BLANK
        for x in range(x0, x1 + 1):
            row[x] = BLANK

    def el(self, mode=0):
        if mode == 0:
            self._erase(self.y, self.x, self.cols - 1)
        elif mode == 1:
            self._erase(self.y, 0, self.x)
        else:
            self._erase(self.y, 0, self.cols - 1)
        self.pending_wrap = False
        return f"\x1b[{mode}K".encode()

    def ed(self, mode=0):
        if mode == 0:
            self._erase(self.y, self.x, self.cols - 1)
            for y in range(self.y + 1, self.rows):
                self._erase(y, 0, self.cols - 1)
        elif mode == 1:
            self._erase(self.y, 0, self.x)
            for y in range(0, self.y):
                self._erase(y, 0, self.cols - 1)
        else:
            for y in range(self.rows):
                self._erase(y, 0, self.cols - 1)
        self.pending_wrap = False
        return f"\x1b[{mode}J".encode()

    def ech(self, n):
        self._erase(self.y, self.x, min(self.cols - 1, self.x + n - 1))
        self.pending_wrap = False
        return f"\x1b[{n}X".encode()

    def _fix_split_wide(self, row):
        for x in range(self.cols):
            if row[x] == CONT and (x == 0 or char_width(row[x - 1][0] or " ") != 2):
                row[x] = BLANK
            if (
                row[x][0]
                and char_width(row[x][0]) == 2
                and (x + 1 >= self.cols or row[x + 1] != CONT)
            ):
                row[x] = BLANK

    def ich(self, n):
        row = self.grid[self.y]
        n = min(n, self.cols - self.x)
        row[self.x : self.x] = [BLANK] * n
        del row[self.cols :]
        self._fix_split_wide(row)
        self.pending_wrap = False
        return f"\x1b[{n}@".encode()

    def dch(self, n):
        row = self.grid[self.y]
        n = min(n, self.cols - self.x)
        del row[self.x : self.x + n]
        row.extend([BLANK] * n)
        self._fix_split_wide(row)
        self.pending_wrap = False
        return f"\x1b[{n}P".encode()

    def il(self, n):
        if self.top <= self.y <= self.bottom:
            self._scroll_down(self.y, self.bottom, n)
        self.x = 0
        self.pending_wrap = False
        # Terminals disagree on whether IL moves the cursor to the left margin.
        return f"\x1b[{n}L\r".encode()

    def dl(self, n):
        if self.top <= self.y <= self.bottom:
            self._scroll_up(self.y, self.bottom, n)
        self.x = 0
        self.pending_wrap = False
        return f"\x1b[{n}M\r".encode()

    def stbm(self, top=None, bottom=None):
        if top is None:
            self.top, self.bottom = 0, self.rows - 1
            out = b"\x1b[r"
        else:
            self.top, self.bottom = top, bottom
            out = f"\x1b[{top + 1};{bottom + 1}r".encode()
        self.x = self.y = 0
        self.pending_wrap = False
        return out

    def sgr(self, *params):
        return ("\x1b[" + ";".join(str(p) for p in params) + "m").encode()

    def open(self, url, params=""):
        self.link = url or None
        return f"\x1b]8;{params};{url}\x1b\\".encode()

    def close(self):
        self.link = None
        return b"\x1b]8;;\x1b\\"

    def osc8_bel(self, url):
        """OSC 8 terminated with BEL, as some programs send it."""
        self.link = url or None
        return f"\x1b]8;;{url}\x07".encode()

    def save_cursor(self):
        self._saved = (self.y, self.x, self.pending_wrap)
        return b"\x1b7"

    def restore_cursor(self):
        self.y, self.x, self.pending_wrap = self._saved
        return b"\x1b8"

    def raw(self, data):
        """Bytes that change nothing the model tracks (and must not cancel a pending wrap)."""
        return data

    def link_text(self, url, s, params=""):
        return self.open(url, params) + self.text(s) + self.close()

    def check_invariants(self):
        for y, row in enumerate(self.grid):
            for x, cell in enumerate(row):
                left = row[x - 1] if x > 0 else BLANK
                if cell == CONT:
                    assert (
                        left[0] and char_width(left[0]) == 2
                    ), f"orphaned right half at {y},{x}"
                elif cell[0] and char_width(cell[0]) == 2:
                    assert (
                        x + 1 < self.cols and row[x + 1] == CONT
                    ), f"wide char without right half at {y},{x}"

    # --- expectations ---

    def expected(self):
        """Per cell (char, url); the right half of a wide char is ("", url of its left half)."""
        out = []
        for row in self.grid:
            r = []
            for x, cell in enumerate(row):
                if cell == CONT:
                    r.append(("", row[x - 1][1]))
                else:
                    r.append(cell)
            out.append(r)
        return out
