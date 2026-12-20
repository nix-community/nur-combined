# docs: `man zshoptions`
# customizations:
setopt AUTO_CD     # type directory name to go there
setopt AUTO_MENU   # show auto-complete menu on double-tab
setopt CDABLE_VARS # allow auto-cd to use my `hash` aliases -- not just immediate subdirs
# setopt CLOBBER  # (zsh default) allow `foo > bar.txt` to overwrite bar.txt
# setopt CORRECT  # try to correct typo'd commands
# setopt EXTENDED_HISTORY  # save timestamps and duration in history file
setopt GLOB_DOTS              # make `echo ~/*` include "hidden" .-prefixed entries
setopt GLOB_STAR_SHORT        # allow `**` as shorthand for `**/*` (i.e. recursive glob)
setopt HIST_EXPIRE_DUPS_FIRST # when history file needs to be trimmed, remove oldest _non-unique_ entry instead of just the oldest entry.
setopt HIST_FCNTL_LOCK        # (nixos default) more reliable locking/concurrency over history file
setopt HIST_FIND_NO_DUPS      # when searching history, skip over entries which have already been shown
setopt HIST_IGNORE_DUPS       # (nixos default) when a command is invoked twice in a row, only add it to history file once
setopt HIST_IGNORE_SPACE      # commands prefixed with ` ` will not enter history
setopt INTERACTIVE_COMMENTS   # allow comments even in interactive shells
setopt NO_BEEP                # don't beep on invalid line-editor operations (e.g. bad completions)
setopt NO_CORRECT             # don't try to correct commands
setopt NO_FLOW_CONTROL        # disable Ctrl+S -> suspend tty, Ctrl+Q -> resume (within zsh's prompt editor)
setopt NO_LIST_AMBIGUOUS      # on partial completion, list the remaining completion options
setopt NOMATCH                # make `echo /file/*/doesntexist` be an error
# setopt NULL_GLOB  # make globs which yield 0 results not be an error
setopt PIPE_FAIL          # when `cmd_a | cmd_b`, make $? be non-zero if *any* of cmd_a or cmd_b fail
setopt PUSHD_SILENT       # `pushd`: don't print directory stack
setopt RM_STAR_SILENT     # disable `rm *` confirmations
setopt SHARE_HISTORY      # share history across all zsh instances (and append to it after each command)
setopt WARN_CREATE_GLOBAL # warn when a function creates a global variable with explicitly declaring that (as `typeset -g`).

# HISTSIZE: max history to keep resident in ram. Default: 30
#           N.B. this limits the size of history searched by ^R, etc, even the on-disk history file contains more entries.
# SAVEHIST: max number of lines to allow in HISTFILE. Default: 0
#           the only reason to set this larger than HISTSIZE seems to be if you're using the history file externally.
HISTSIZE=1000000
SAVEHIST=1000000
HISTFILE="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/history"
# HISTORY_IGNORE is evaluated at the moment history is saved *to disk*;
# it doesn't affect the per-shell history (define the `zshaddhistory` function for that).
HISTORY_IGNORE='(sane-shutdown *|sane-reboot *|rm *|nixos-rebuild.* switch|switch)'

# zmv is a way to do rich moves/renames, with pattern matching/substitution.
# see for an example: <https://filipe.kiss.ink/zmv-zsh-rename/>
# autoload -Uz zmv

# enable colors for `ls` output (and `tree` output)
# TODO: give it a *value*: <https://github.com/trapd00r/LS_COLORS/blob/810ce8cac886ac50e75d84fb438b549a1f9478ee/lscolors.sh>
# export LS_COLORS=''
