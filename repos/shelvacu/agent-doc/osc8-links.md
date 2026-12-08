# OSC 8 links through tmux and mosh into Konsole

`nix build .#checks.x86_64-linux.osc8-links` checks that OSC 8 hyperlinks drawn by a
program reach Konsole intact through each of: nothing, tmux, mosh, and mosh running
tmux. For every cell, it checks the text, the link ctrl-click opens, and which cells
hovering underlines.

## Pieces

- `tests/osc8-links/vtmodel.py`: reference model of a VT subset that tracks the link
  of every cell. Scenarios build their output through it, so the model always knows
  the expected screen.
- `tests/osc8-links/scenarios.py`: named scenarios (adjacent links, stray closes,
  margin wraps, wide chars, erases, ICH/DCH/IL/DL, scroll regions, a less-like pager,
  an Ink/Claude Code-like redraw, links that change while the cursor goes elsewhere,
  tmux windows and splits), plus seeded random ones (`fuzzNNN`).
- `tests/osc8-links/harness.py`: runs each scenario in a pty (24x80, TERM
  xterm-256color) under each layer stack with `app.py` as the program. It writes
  `<layers>/<scenario>/stream.bin` (what the outer terminal received) and
  `checks.json` (checkpoint offsets with the expected grid). Checkpoints are taken
  after output has been quiet for 0.25 s, or 0.6 s with mosh. `tmux.conf` matches
  `common/nixos.nix`.
- `Osc8ReplayTest` (added to Konsole by `overlays/konsole-osc8/osc8-fixes.patch`)
  feeds `stream.bin` into `Vt102Emulation` and runs the same filter chain a view
  uses. It skips when `OSC8_REPLAY_DIR` is unset.

## Running it outside nix

```
python3 tests/osc8-links/harness.py /tmp/cap --fuzz 8 [--layers mosh-tmux] [--only REGEX] [--jobs 4]
# in a konsole build tree (cmake -DBUILD_TESTING=ON):
QT_QPA_PLATFORM=offscreen OSC8_REPLAY_DIR=/tmp/cap/mosh-tmux ./bin/Osc8ReplayTest [replay:fuzz003]
```

Debugging aids for the replay test:
- `OSC8_REPLAY_DUMP=1` lists the links Konsole recorded at each failing checkpoint.
- `OSC8_REPLAY_BISECT=1` feeds one byte at a time and stops at the first byte after
  which a recorded link no longer matches the text under it. This check only runs
  while no link is open.
- `QT_LOGGING_RULES=org.kde.konsole.osc8.debug=true` traces every extractor decision.

## Bugs found (all fixed by the overlays)

Konsole 26.04.3 with the old `!1325` backport:
- Every OSC 8 toggled link capture. mosh's resent opens and stray closes therefore
  put it out of step. It recorded a link from the cursor at the open to the cursor at
  the close. mosh moves the cursor (e.g. to the prompt) before closing, so hovering
  underlined half the screen. Overwritten links were never dropped. Fixed upstream
  in !1329–!1331, backported in `upstream-osc8.patch`.
- Still present in that series (fixed in `osc8-fixes.patch`):
  - erasing cells of the open link, then writing more under it, joined the
    segment across the erased cells;
  - a link wrapped onto two lines lost its visible half when the other half
    scrolled away (alternate screen) or out of view (filter);
  - ICH/DCH on one line of a wrapped link dropped the whole link;
  - cutting a wide character in half left an empty slice that still claimed a cell;
  - links drawn over while another link was still open stayed hoverable until
    that link closed. mosh re-opens the app's current link after every frame.

mosh 1.4.0 with the OSC 8 backport (fixed in `wrap-and-hyperlink-moves.patch`):
- `ESC \` (ST) and `ESC ( B` (part of xterm's sgr0, which tmux sends) were unknown
  sequences, and unknown sequences cancel a pending wrap. A link or styled run ending
  at the right margin made the next character overwrite the last column. A standalone
  BEL did the same.
- The renderer moved the cursor with a link open, which terminals that record links
  by position turn into huge ranges. It now closes the link before any cursor move
  and before CR/LF.

Known differences the random scenarios avoid, since they concern text, not links:
- which controls cancel a pending wrap;
- writing or erasing from the right half of a wide character;
- ICH/DCH on rows that hold wide characters;
- whether IL/DL return to column 0.

## Old build

To see the original bug, build `Osc8ReplayTest` against Konsole with the old patch.
Define `OSC8_REPLAY_OLD_API` and add a `url()` accessor to `EscapeSequenceUrlHotSpot`.
Then replay captures made with the old mosh. `only_link_changes` ("link drawn, cursor
at bottom") underlines lines 4–22 from one link.

The overlays are version-guarded: Konsole 26.04.3 (fw, quasar2) and mosh 1.4.0.
