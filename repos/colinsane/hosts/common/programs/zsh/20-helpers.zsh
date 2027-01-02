# auto-cd into any of these dirs by typing them and pressing 'enter'.
# in case of ambiguity, prefix with ~ e.g. ~3rd.
hash -d 3rd="$HOME/dev/3rd"
hash -d dev="$HOME/dev"
hash -d knowledge="$HOME/knowledge"
hash -d nixos="$HOME/nixos/master"
hash -d nixpkgs="$HOME/ref/repos/NixOS/nixpkgs/master"
hash -d ref="$HOME/ref"
hash -d secrets="$HOME/knowledge/secrets"
hash -d tmp="$HOME/tmp"
hash -d uninsane="$HOME/dev/uninsane"
hash -d Videos="$HOME/Videos"

# enable tab-completion for user git subcommands
zstyle ':completion:*:*:git:*' user-commands \
  ${${(M)${(k)commands}:#git-*}/git-/}

### aliases
# aliases can be defined in any order, regardless of how they reference eachother.
# but they must be defined before any functions which use them.
#
alias -- :fg=fg
alias -- :q=exit
## common typos:
alias -- :Q=:q
alias -- cd..='cd ..'
alias -- cd../='cd ../'
alias -- eci5=exit
alias -- ecit=exit
alias -- eciy=exit
alias -- exi5=exit
alias -- exiy=exit
## overcome poor defaults
# lsof: use port *numbers*, not names
alias -- lsof='lsof -P'
alias -- quit=exit
# tcpdump: use port *numbers*, not names
alias -- tcpdump='tcpdump -n'
#
# ls helpers (eza is a nicer `ls`)
# --hyperlink makes things clickable on wezterm
# see: <https://wezterm.org/recipes/hyperlinks.html#requirements>
# alias ls="eza --time-style=long-iso --bytes --hyperlink auto"
_EZA_FLAGS=(--time-style=long-iso --bytes)
function ls() {
  emulate -L zsh
  setopt err_return nounset pipefail
  if command -v eza >/dev/null; then
    eza "${_EZA_FLAGS[@]}" "$@"
  else
    command ls "$@"
  fi
}

# like `ls --oneline`
function l1() {
  emulate -L zsh
  setopt err_return nounset pipefail
  if command -v eza >/dev/null; then
    # `eza --oneline` implies `--long`.
    # `COLUMNS=1 eza` forces 1-line-per-item, without implying `--long`.
    COLUMNS=1 eza "${_EZA_FLAGS[@]}" "$@"
  else
    command ls -1 "$@"
  fi
}

# these should be compatible with `ls=eza` and plain `ls` (for minimal environments).
# flag support:
# - -a|--all: eza, ls
# - -l: eza, ls
# - --long: eza ONLY
# - --sort time: eza, ls
# - -rt: ls ONLY
alias l="ls"
alias la="ls -a"
alias lal="ls -al"
alias ll="ls -l"
alias lla="ls -al"
alias lrt="ls -l --sort time"

# escape to use the original (coreutils) `ls`
alias _ls="command ls"

### functions
# N.B. functions must be defined _after_ any aliases they reference;
# alias expansion appears to happen at definition time, not call time.
function c() {
  # list a dir after entering it
  emulate -L zsh
  setopt err_return nounset pipefail
  cd "$@"
  ll
}
function ct() {
  # list a dir after entering it, based on time
  emulate -L zsh
  setopt err_return nounset pipefail
  cd "$@"
  lrt
}
function deref() {
  # convert a symlink into a plain file of the same content
  emulate -L zsh
  setopt err_return nounset pipefail
  if [ -L "$1" ] && [ -f "$1" ]; then
    cp --dereference "$1" "$1.deref"
    mv -f "$1.deref" "$1"
  fi
  chmod u+w "$1"
}

function edit() {
  # edit a file, creating leading directories if necessary.
  emulate -L zsh
  setopt err_return nounset pipefail
  local file=$1
  local dir=$(dirname $file)
  [[ -n "$dir" ]] && mkdir -p "$dir"
  [[ -n "$file" ]] && "${EDITOR:-vim}" "$file"
}
alias :e="edit"

function nd() {
  # enter a directory, creating it if necessary
  emulate -L zsh
  setopt err_return nounset pipefail
  mkdir -p "$1"
  pushd "$1"
}

function _cdNamed() {
  # N.B.: we want to inherit the caller's `auto_cd` option, so use `setopt local_options` instead of `emulate -L zsh`.
  # both create a new option namespace; `emulate -L` resets all options within it while `setopt local_options` does not.
  setopt local_options err_return nounset pipefail
  local name=$1
  shift
  local d=${nameddirs[$name]-}
  if [[ -n "$d" ]] && [[ "$d" == "$PWD/$name/"* ]]; then
    # if the named dir is a descendent of an entry in PWD with the same name, descend all the way
    ~"$name" "$@"
  else
    # otherwise, defer to zsh's default auto-cd behavior
    command "$name" "$@"
  fi
}

function nixos() {
  setopt local_options err_return nounset pipefail
  _cdNamed nixos "$@"
}

function nixpkgs() {
  setopt local_options err_return nounset pipefail
  _cdNamed nixpkgs "$@"
}

function offline() {
  # run some command in a sandbox that lacks network access, but is otherwise about the same.
  setopt local_options err_return nounset pipefail
  bunpen --bunpen-private-lo --bunpen-path / --bunpen-cap all --bunpen-try-keep-users --bunpen-keep-pid "$@"
}

function repo() {
  # navigate to a local checkout of the source code for repo (i.e. package) $1
  eval $(sane-clone "$1")
}

# rsync, but with sane defaults
alias sane-rcp='rsync -arv --progress --append-verify'

function switch() {
  emulate -L zsh
  setopt err_return nounset pipefail
  local dir="$PWD"
  while [[ "$dir" != $(dirname "$dir") ]] && ! [[ -x "$dir/scripts/deploy" ]]; do
    dir=$(dirname "$dir")
  done
  if ! [[ -x "$dir/scripts/deploy" ]]; then
    dir=~/nixos/master
  fi

  (cd "$dir" && ./scripts/deploy "$@")
}

function tmp() {
  emulate -L zsh
  setopt err_return nounset pipefail
  local today=$(date '+%Y-%m-%d')
  if [[ -d ~/tmp/$today ]]; then
    c ~/tmp/$today
  else
    # TODO: if yesterday's directory exists, and the last-modified-time is within 6hrs of now,
    #       we can assume it's the same "day" and cd into the existing directory.
    ct ~/tmp
  fi
}

# this achieves two things:
# 1. allow select git subcommands to execute within the shell, instead of as a subprocess (`git work ...`, `git pr ...`).
# 2. give higher precedence to git extensions than git builtins (e.g. `git cherry-pick` will prefer a `git-cherry-pick` binary over the builtin).
function git() {
  emulate -L zsh
  setopt err_return nounset pipefail
  if [ "$#" -ne 0 ] && command -v "git-$1" >/dev/null; then
    local subcommand=$1
    shift
    # allow extensions to override builtin git behavior (e.g. git-sane's `git-cherry-pick` extension)
    "git-$subcommand" "$@"
  else
    # default git resolution
    command git "$@"
  fi
}
# HACK: expand `git cp=cherry-pick` alias here instead of inside git
# because git's alias expansion would route that to the builtin `cherry-pick`, not my git-sane `git-cherry-pick`.
function git-cp() {
  emulate -L zsh
  setopt err_return nounset pipefail
  git cherry-pick "$@"
}

# HACK to support `git work NEW_DIR`, `git pr FOO`, ...: in order for this to `cd` into NEW_DIR,
# it has to run as a shell function -- not a subprocess.
# TODO: this should live in the `git-sane` package itself.
function git-pr() {
  emulate -L zsh
  setopt err_return nounset pipefail
  local dir
  dir=$(command git pr "$@")
  if [ -n "$dir" ]; then
    cd "$dir"
  fi
}
function git-work() {
  emulate -L zsh
  setopt err_return nounset pipefail
  local dir
  dir=$(command git work "$@")
  if [ -n "$dir" ]; then
    cd "$dir"
  fi
}
