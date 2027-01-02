# shellcheck shell=bash
# Common functions, sourced by the scripts in the image.
warn() { echo "${0##*/}: warning: $*" >&2; }

fail() {
  echo "${0##*/}: $*" >&2
  exit 1
}

wait_for() { # SECONDS COMMAND...
  local left=$1
  shift
  until "$@"; do
    [[ $left -gt 0 ]] || return 1
    left=$((left - 1))
    sleep 1
  done
}

# Goes online first, if needed.
install_packages() { # PACKAGE...
  if apk info -e "$@" &>/dev/null; then
    return
  fi
  if [[ -z $(ip route show default) ]]; then
    net-up || exit 1
  fi
  apk add "$@" || fail "cannot install the packages"
}
