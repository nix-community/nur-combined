typeset -A key

# from nixos' stock /etc/zinputrc, but i'll choose to set only what i need, instead:
# key[Home]=${terminfo[khome]}
# key[End]=${terminfo[kend]}
# key[Insert]=${terminfo[kich1]}
# key[Delete]=${terminfo[kdch1]}
# key[Up]=${terminfo[kcuu1]}
# key[Down]=${terminfo[kcud1]}
# key[Left]=${terminfo[kcub1]}
# key[Right]=${terminfo[kcuf1]}
# key[PageUp]=${terminfo[kpp]}
# key[PageDown]=${terminfo[knp]}

# emulate bash keybindings
bindkey -e
# emulate vim keybindings (a.k.a. `setopt VI`)
# bindkey -v

# fixup bindings not handled by bash, see: <https://wiki.archlinux.org/title/Zsh#Key_bindings>
# `bindkey -e` seems to define most of the `key` array. everything in the Arch defaults except for these:
if [[ -z "${key[Backspace]}" ]]; then
  key[Backspace]="${terminfo[kbs]}"
fi
if [[ -z "${key[Control-Left]}" ]]; then
  key[Control-Left]="${terminfo[kLFT5]}"
fi
if [[ -z "${key[Control-Right]}" ]]; then
  key[Control-Right]="${terminfo[kRIT5]}"
fi
if [[ -z "${key[Delete]}" ]]; then
  key[Delete]="${terminfo[kdch1]}"
fi
if [[ -z "${key[Shift-Tab]}" ]]; then
  key[Shift-Tab]="${terminfo[kcbt]}"
fi

# XXX(2025-04-12): Control-Left and Control-Right sometimes _still_ don't exist (e.g. raw TTYs, ssh).
# build them from `^` + `Left` instead:
if [[ -z "${key[Left]}" ]]; then
  key[Left]="${terminfo[kcub1]}"
fi
if [[ -z "${key[Right]}" ]]; then
  key[Right]="${terminfo[kcuf1]}"
fi
if [[ -z "${key[Control-Left]}" ]] && [[ -n "${key[Left]}" ]]; then
  key[Control-Left]="^${key[Left]}"
fi
if [[ -z "${key[Control-Right]}" ]] && [[ -n "${key[Right]}" ]]; then
  key[Control-Right]="^${key[Right]}"
fi

bindkey -- "${key[Delete]}" delete-char
bindkey -- "${key[Control-Left]}" backward-word
bindkey -- "${key[Control-Right]}" forward-word

# or manually recreate what i care about...
# key[Left]=${terminfo[kcub1]}
# key[Right]=${terminfo[kcuf1]}
# bindkey '^R'               history-incremental-search-backward
# bindkey '^A'               beginning-of-line
# bindkey '^E'               end-of-line
# bindkey "^${key[Left]}"    backward-word
# bindkey "^${key[Right]}"   forward-word

# disable "flow control" (Ctrl+S to suspend terminal, Ctrl+Q to resume).
# recommended here: <https://forum.endeavouros.com/t/alacritty-flow-control-turn-off/6199/12>
# explained here: <https://tdudziak.com/2026/02/28/xon-xoff-tty.html>
# XXX(2026-12-18): IIUC it's the responsibility of each application which enters "raw" mode to
# disable flow control, itself.
# - [x] neovim: correctly disables flow control by default
# - [x] zsh/zle: disables flow control if `setopt NO_FLOW_CONTROL` (for its prompt editor)
# - [x] less: disables flow control manually (not via ixon)
# - [x] vim: disables flow control based on TERM env var (terminfo?)
#   - [x] vim on alacritty: disables flow control
#   - [ ] vim on TERM=linux (plain console): doesn't disable flow control
# - [ ] more: doesn't disable flow control
# in other contexts, e.g. `cat`, flow control allows to pause fast-moving output so you can read it.
# alternatives to `stty -ixon`:
# - `stty ixany` keeps ^S as "pause", but causes *any* keypress to resume the tty (not only ^Q).
# - a terminal emulator could use `TIOCPKT` mode to be notified of stop/start, and render an indicator.
#   no known terminal does this as of 2026-12-18. libvte has partial support (logs debug messages for start/stop).
# stty -ixon
