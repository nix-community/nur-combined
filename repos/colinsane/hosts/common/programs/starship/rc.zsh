# the normal way to use starship is to write, here:
# ```
# eval "$(starship init zsh)"
# ```
#
# but that's opaque, and does a whole lot more than we actually need.
# i want to patch some parts of the generated config, so below is the inlined `starship init`
# with irrelevant parts (e.g. zsh 4.x compat) removed
# and with the parts i care about (PROMPT, RPROMPT, PROMPT2) edited slightly from their defaults.
#
# --- original starship docs ---
# ZSH has a quirk where `preexec` is only run if a command is actually run (i.e
# pressing ENTER at an empty command line will not cause preexec to fire). This
# can cause timing issues, as a user who presses "ENTER" without running a command
# will see the time to the start of the last command, which may be very large.
#
# To fix this, we create STARSHIP_START_TIME upon preexec() firing, and destroy it
# after drawing the prompt. This ensures that the timing for one command is only
# ever drawn once (for the prompt immediately after it is run).

zmodload zsh/parameter  # Needed for `jobstates` builtin
zmodload zsh/datetime  # Needed for `epochtime` builtin

# returns the current timestamp, as nanoseconds since epoch
_sane_starship_get_ns() {
  emulate -L zsh
  setopt err_return nounset pipefail
  local -i now_ns
  local secs nsecs
  for secs nsecs in $epochtime; do
    now_ns='secs * 1000000000 + nsecs'
  done
  return 'now_ns'
}
functions -M _sane_starship_get_ns 0 0

typeset -i _SANE_STARSHIP_CMD_START_NS
typeset -i _SANE_STARSHIP_CMD_END_NS
typeset -i _SANE_STARSHIP_CMD_STATUS
typeset -a _SANE_STARSHIP_PIPE_STATUS

# runs before each new command line.
prompt_starship_precmd() {
  # record `$?` status before anything else -- even `emulate` or `setopt` (?) would lose it
  _SANE_STARSHIP_CMD_STATUS=$?
  _SANE_STARSHIP_PIPE_STATUS=(${pipestatus[@]})

  emulate -L zsh
  setopt err_return nounset pipefail

  _SANE_STARSHIP_CMD_END_NS='_sane_starship_get_ns()'
}

# runs after the user submits the command line, but before it is executed and
# only if there's an actual command to run
prompt_starship_preexec() {
  emulate -L zsh
  setopt err_return nounset pipefail
  _SANE_STARSHIP_CMD_START_NS='_sane_starship_get_ns()'
}

sane_starship_render() {
  emulate -L zsh
  setopt err_return nounset pipefail

  local -i duration_ms
  local -i cmd_status
  local pipe_status
  if (( _SANE_STARSHIP_CMD_END_NS > _SANE_STARSHIP_CMD_START_NS )) && (( _SANE_STARSHIP_CMD_START_NS != 0 )); then
    # the command is complete -> render all fields
    duration_ms='(_SANE_STARSHIP_CMD_END_NS - _SANE_STARSHIP_CMD_START_NS + 500000) / 1000000'
    cmd_status=${_SANE_STARSHIP_CMD_STATUS}
    pipe_status=${_SANE_STARSHIP_PIPE_STATUS[*]}
  fi
  # XXX colin: specify `GIT_CONFIG_NOSYSTEM=1` to avoid a `git config` subshell in starship's gix backend (/etc/gitconfig doesn't exist, so no behavioral change)
  STARSHIP_SHELL=zsh GIT_CONFIG_NOSYSTEM=1 starship prompt --terminal-width="${COLUMNS:-}" --keymap="${KEYMAP:-}" --status="${cmd_status:-}" --pipestatus="${pipe_status[*]:-}" --cmd-duration="$duration_ms" --jobs="${#jobstates[@]}"
}

# Add hook functions
autoload -Uz add-zsh-hook
# these zsh hooks are named precisely `prompt_<theme>_<hook>`
# for compatibility with Zsh's prompt system. See
# https://github.com/zsh-users/zsh/blob/2876c25a28b8052d6683027998cc118fc9b50157/Functions/Prompts/promptinit#L155
add-zsh-hook precmd prompt_starship_precmd
add-zsh-hook preexec prompt_starship_preexec

setopt promptsubst

PROMPT='$(sane_starship_render)'
# RPROMPT=(the same as $PROMPT but with --right)  -- omitted because my config would render nothing
# PROMPT2="$(starship prompt --continuation)"
# inlined `PROMPT2` for better runtime perf:
PROMPT2='%F{8}❯%f '
