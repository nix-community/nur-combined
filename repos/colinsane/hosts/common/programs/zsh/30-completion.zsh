# enable autocompletion
# this involves scanning ~1000 files every time, and then either reading the cache, or regenerating it.
# - cache hit:   13ms  (8ms to scan, 4ms to load)
# - cache miss: 139ms
# N.B.: `compinit -d ...` silently doesn't write zcompdump if the parent directory doesn't exist.

autoload -U compinit

typeset -U fpath  # dedupe entries
() {
  # fpath comes pre-initialized with one entry, containing just zsh's builtin functions.
  # prepend the XDG_DATA_DIRS items to it, so that the earliest XDG_DATA_DIR takes precedence over the latest.
  typeset -a userdirs
  local d
  for d in ${(s.:.)XDG_DATA_DIRS}; do
    userdirs+=("$d/zsh/site-functions")
  done
  fpath=("${userdirs[@]}" "${fpath[@]}")
}

compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
