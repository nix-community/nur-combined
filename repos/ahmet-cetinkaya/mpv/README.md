# mpv configuration

Plain mpv config files, kept in this repository. They do not depend on Nix.

## Setup on any Linux distribution

    ln -sfn ~/Configs/mpv ~/.config/mpv
    ~/Configs/mpv/install-scripts.sh

On NixOS the symlink comes from `modules/apps/multimedia.nix`, so only the second command is needed.
The script needs `curl`, `unzip` and `sha256sum`.

## Layout

- `mpv.conf`: turns off the built-in on-screen controller, which uosc replaces, and holds the picture presets.
- `input.conf`: key bindings and the uosc right-click menu (lines ending in `#! Title`).
- `script-opts/`: settings for uosc, skipsilence, memo and SmartSkip.
- `scripts.lock`: pinned version, SHA-256 and URL of each third-party script.
- `install-scripts.sh`: downloads the scripts below into `scripts/` and `fonts/` (both ignored by git).
  Every download is checked against the SHA-256 in `scripts.lock`. A mismatch stops the install.
- `update-scripts.sh`: moves the pins in `scripts.lock` to the newest upstream version.

## Scripts

| Script | Version | Licence |
| --- | --- | --- |
| [uosc](https://github.com/tomasklaen/uosc) (interface and menu, includes a prebuilt `ziggy` helper) | 5.13.0 | LGPL-2.1 and MIT |
| [thumbfast](https://github.com/po5/thumbfast) (seek bar thumbnails) | commit `0f711de` | MPL-2.0 |
| [memo](https://github.com/po5/memo) (recent files menu, key `h`) | commit `e062461` | GPL-3.0-only |
| [SmartSkip](https://github.com/Eisa01/mpv-scripts#smartskip) (skips intro, opening, ending and preview chapters) | commit `b9e6374` | BSD-2-Clause |
| [skipsilence](https://codeberg.org/ferreum/mpv-skipsilence) (speeds up silence) | commit `75e1334` | GPL-2.0-only |

Versions, hashes and URLs live in `scripts.lock`. To update:

    ~/Configs/mpv/update-scripts.sh    # moves the pins to the newest upstream version, edits scripts.lock only
    git -C ~/Configs diff mpv/scripts.lock
    ~/Configs/mpv/install-scripts.sh

On NixOS, `ac-nix-update` runs the first and third step before `nix flake update`.
uosc follows the newest `MAJOR.MINOR.PATCH` release tag. thumbfast and skipsilence follow the
upstream default branch, so they can move to an unreleased commit: read the diff before you keep it.
The hashes prove a download does not change afterwards, not that upstream was audited.

## Keys

- Right click or `Menu`: open the menu.
- `F2`: toggle silence skipping
- `F3` / `F4`: lower / raise the silence threshold
- `h`: recently played files
- `Ctrl+1` / `Ctrl+2`: brighten / brighten strongly (also under the `Picture` menu)
- `Ctrl+3`: toggle the shadow lift filter
- `Ctrl+0`: reset the picture adjustments
- `Shift` + scroll: gamma; `Alt` + scroll: brightness
- `1`-`8`: mpv defaults for contrast, brightness, gamma and saturation
- mpv saves these adjustments per file on quit and restores them when the file is resumed.
- `<` / `>`: previous / next file (SmartSkip also uses them for chapter countdowns)
- Opening and ending chapters named `OP`, `Opening`, `ED`, `Ending` are skipped after a 3 second countdown. `Esc` cancels it.
