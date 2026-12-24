# zsh/prezto complains if zshrc doesn't exist or is empty;
# preserve this comment to prevent that from ever happening.

# only execute this file once per shell.
if [ -n "${__ETC_ZSHENV_SOURCED-}" ]; then
  return
fi
__ETC_ZSHENV_SOURCED=1

# source initial environment, e.g. $PATH.
# do this early, as rc.d files may assume certain binaries to already be present ambiently.
# /etc/set-environment itself exports `__NIXOS_SET_ENVIRONMENT_DONE` when sourced
# also available as ${config.system.build.setEnvironment}
if [ -z "${__NIXOS_SET_ENVIRONMENT_DONE-}" ] && [ -e /etc/set-environment ]; then
  source /etc/set-environment
  () {
    emulate -L zsh
    local env
    for env in ~/.config/environment.d/*.conf; do
      # surround with `set -o allexport` since environment.d doesn't explicitly `export` their vars
      set -a
      source "$env"
      set +a
    done
  }
  # N.B. ~/.config/environment.d is sourced by ~/.profile, later in the init process.
fi

# TODO: should the below be guarded, to only run once per shell?

# allow extensions (e.g. starship) to hook zsh startup
# `(N)` at the end of a glob means to not error on zero matches
for f in ~/.config/zsh/rc.d/*(N); do
  source "$f"
done

# run any additional, sh-generic commands (useful for e.g. launching a login manager on login)
if [[ -e ~/.profile ]]; then
  source ~/.profile
fi
