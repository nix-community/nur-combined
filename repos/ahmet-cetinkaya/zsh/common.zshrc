## Common ZSH Configuration
## Sourced by both .zshrc-nixos and .zshrc-generic

## General
ENABLE_CORRECTION="true"
export EDITOR='nvim'
export LANG=en_US.UTF-8
export LANGUAGE=en_US.UTF-8
export LC_ALL=en_US.UTF-8
export LC_TYPE=en_US.UTF-8

## Local secrets (not tracked in git; see zsh/.env)
if [[ -f "$HOME/Configs/zsh/.env" ]]; then
  set -a
  source "$HOME/Configs/zsh/.env"
  set +a
fi

## OmniRoute gateway: the two values come from agent-ctrl's .env, so there is one source.
# The omniroute-image skill reads them. Other keys in that file stay out of the environment.
if [[ -r "$HOME/.agent-ctrl/.env" ]]; then
  while IFS='=' read -r env_key env_value; do
    case $env_key in
      OMNIROUTE_BASE_URL | OMNIROUTE_AUTH_TOKEN)
        env_value=${env_value#[\"\']}
        env_value=${env_value%[\"\']}
        export "$env_key=$env_value"
        ;;
    esac
  done <"$HOME/.agent-ctrl/.env"
  unset env_key env_value
fi

## Global Tools
export GPG_TTY=$(tty)
export PATH="$PATH:$HOME/.bun/bin"
export PATH="$PATH:$HOME/.cargo/bin"
export PATH="$PATH:$HOME/.dotnet/tools"
export PATH="$PATH:$HOME/.npm-global/bin"
export PATH="$PATH:$HOME/.pub-cache/bin"
export PATH="$PATH:$HOME/go/bin"

HISTFILE=$HOME/.zsh_history
HISTSIZE=10000
SAVEHIST=10000

## Preferences
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_SVCUTIL_TELEMETRY_OPTOUT=1
export OMO_DISABLE_POSTHOG=1
export OMO_DISABLE_TELEMETRY=1
export DO_NOT_TRACK=1
if command -v dotnet >/dev/null 2>&1; then
  export DOTNET_ROOT="$(dirname "$(readlink -f "$(command -v dotnet)")")"
fi

# Per-directory environments from .envrc. Required for OpenCode's {env:VAR}
# config substitution, which reads the process environment at startup.
if command -v direnv >/dev/null 2>&1; then
  eval "$(direnv hook zsh)"
fi

## Keybindings
if (( ${+terminfo[smkx]} )) && (( ${+terminfo[rmkx]} )); then
  function zle-line-init() {
    echoti smkx
  }
  function zle-line-finish() {
    echoti rmkx
  }
  zle -N zle-line-init
  zle -N zle-line-finish
fi

bindkey -e

# [PageUp]/[PageDown] - history navigation
if [[ -n "${terminfo[kpp]}" ]]; then
  bindkey -M emacs "${terminfo[kpp]}" up-line-or-history
  bindkey -M viins "${terminfo[kpp]}" up-line-or-history
  bindkey -M vicmd "${terminfo[kpp]}" up-line-or-history
fi
if [[ -n "${terminfo[knp]}" ]]; then
  bindkey -M emacs "${terminfo[knp]}" down-line-or-history
  bindkey -M viins "${terminfo[knp]}" down-line-or-history
  bindkey -M vicmd "${terminfo[knp]}" down-line-or-history
fi

# [Up-Arrow]/[Down-Arrow] - fuzzy history search
autoload -U up-line-or-beginning-search
zle -N up-line-or-beginning-search
bindkey -M emacs "^[[A" up-line-or-beginning-search
bindkey -M viins "^[[A" up-line-or-beginning-search
bindkey -M vicmd "^[[A" up-line-or-beginning-search
if [[ -n "${terminfo[kcuu1]}" ]]; then
  bindkey -M emacs "${terminfo[kcuu1]}" up-line-or-beginning-search
  bindkey -M viins "${terminfo[kcuu1]}" up-line-or-beginning-search
  bindkey -M vicmd "${terminfo[kcuu1]}" up-line-or-beginning-search
fi

autoload -U down-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey -M emacs "^[[B" down-line-or-beginning-search
bindkey -M viins "^[[B" down-line-or-beginning-search
bindkey -M vicmd "^[[B" down-line-or-beginning-search
if [[ -n "${terminfo[kcud1]}" ]]; then
  bindkey -M emacs "${terminfo[kcud1]}" down-line-or-beginning-search
  bindkey -M viins "${terminfo[kcud1]}" down-line-or-beginning-search
  bindkey -M vicmd "${terminfo[kcud1]}" down-line-or-beginning-search
fi

# [Home]/[End]
if [[ -n "${terminfo[khome]}" ]]; then
  bindkey -M emacs "${terminfo[khome]}" beginning-of-line
  bindkey -M viins "${terminfo[khome]}" beginning-of-line
  bindkey -M vicmd "${terminfo[khome]}" beginning-of-line
fi
if [[ -n "${terminfo[kend]}" ]]; then
  bindkey -M emacs "${terminfo[kend]}" end-of-line
  bindkey -M viins "${terminfo[kend]}" end-of-line
  bindkey -M vicmd "${terminfo[kend]}" end-of-line
fi

# [Shift-Tab] - reverse menu complete
if [[ -n "${terminfo[kcbt]}" ]]; then
  bindkey -M emacs "${terminfo[kcbt]}" reverse-menu-complete
  bindkey -M viins "${terminfo[kcbt]}" reverse-menu-complete
  bindkey -M vicmd "${terminfo[kcbt]}" reverse-menu-complete
fi

# [Backspace]/[Delete]
bindkey -M emacs '^?' backward-delete-char
bindkey -M viins '^?' backward-delete-char
bindkey -M vicmd '^?' backward-delete-char
if [[ -n "${terminfo[kdch1]}" ]]; then
  bindkey -M emacs "${terminfo[kdch1]}" delete-char
  bindkey -M viins "${terminfo[kdch1]}" delete-char
  bindkey -M vicmd "${terminfo[kdch1]}" delete-char
else
  bindkey -M emacs "^[[3~" delete-char
  bindkey -M viins "^[[3~" delete-char
  bindkey -M vicmd "^[[3~" delete-char
  bindkey -M emacs "^[3;5~" delete-char
  bindkey -M viins "^[3;5~" delete-char
  bindkey -M vicmd "^[3;5~" delete-char
fi

# Ctrl combinations
bindkey -M emacs '^[[3;5~' kill-word
bindkey -M viins '^[[3;5~' kill-word
bindkey -M vicmd '^[[3;5~' kill-word
bindkey -M emacs '^[[1;5C' forward-word
bindkey -M viins '^[[1;5C' forward-word
bindkey -M vicmd '^[[1;5C' forward-word
bindkey -M emacs '^[[1;5D' backward-word
bindkey -M viins '^[[1;5D' backward-word
bindkey -M vicmd '^[[1;5D' backward-word

bindkey '\ew' kill-region
bindkey -s '\el' 'ls\n'
bindkey '^r' history-incremental-search-backward
bindkey ' ' magic-space

autoload -U edit-command-line
zle -N edit-command-line
bindkey '\C-x\C-e' edit-command-line

bindkey "^[m" copy-prev-shell-word

## Aliases
# Show the real command before an alias or replacement runs, dimmed on stderr.
print_real_command() { print -ru2 -- $'\e[2m'"→ $*"$'\e[0m' }

# preexec gets the typed line in $1 and the alias-expanded line in $3; zsh also
# collapses whitespace in $3, so both sides are compared as shell words to avoid
# echoing commands that only differ in spacing.
print_expanded_alias() {
  local typed_words="${(j: :)${(z)1}}"
  local expanded_words="${(j: :)${(z)3}}"
  [[ "$typed_words" == "$expanded_words" ]] && return
  print_real_command "$3"
}
autoload -Uz add-zsh-hook
add-zsh-hook preexec print_expanded_alias

# exa reads stdin when it gets no path and stdin is not a tty (hangs in agent shells),
# so close stdin and pass "." explicitly when only options are given.
# Without exa the original ls runs unchanged.
# Home Manager defines an `ls` alias; zsh refuses to define a function over an alias.
unalias ls 2>/dev/null
ls() {
  (( $+commands[exa] )) || { command ls "$@"; return }
  local -a ls_paths=("${(@)argv:#-*}")
  (( ${#ls_paths} )) || set -- "$@" .
  local -a exa_command=(exa -lah --color=always --group-directories-first --icons=always --hyperlink=always "$@")
  # preexec cannot see inside functions, and agent shells must stay quiet.
  [[ -o interactive ]] && print_real_command "${(q-)exa_command[@]}"
  "${exa_command[@]}" </dev/null
}
lls() { ls -T "$@" }

alias vim='NVIM_APPNAME=nvim-ac nvim'

# Paging off keeps cat semantics; bat prints plain output when piped.
# Guarded because generic.zshrc hosts may not have bat installed.
(( $+commands[bat] )) && alias cat='bat --paging=never'

alias oc='opencode'
alias cc='claude'
# Launch policy lives in agent-ctrl.
claude() { bash "$HOME/.agent-ctrl/settings/claude/launcher.sh" "$@"; }
# Same, with the Bash sandbox on.
claude-strict() { bash "$HOME/.agent-ctrl/settings/claude/strict/launcher.sh" "$@"; }
# Antigravity CLI always runs through OmniRoute: apply copies the launcher, with the gateway values filled in, to ~/.gemini.
agy() {
  [[ -t 2 ]] && print -u2 "agy: routing through OmniRoute (agy-google starts the original with Google sign-in)"
  bash "$HOME/.gemini/omniroute-agy.sh" "$@"
}
# The original Antigravity CLI with the Google sign-in, bypassing OmniRoute.
agy-google() { command agy "$@"; }

## Startup
#inshellisense
clear
export PATH="$HOME/.local/bin:$PATH"
