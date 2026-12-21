# shellcheck shell=bash
# Mise via modot (home lazy tool). Prefer ~/.local/bin/mise from this module.

# Shims stay out of PATH: they point at ~/.local/bin/mise, whose modot lazy
# wrapper does not preserve argv[0], so a shim named after a tool re-enters
# mise instead of running that tool. `mise activate` still adds each active
# tool's real bin directory. Keep the global config setting and env override
# in sync so neither activation nor stale hooks prepend the shims dir.
export MISE_ACTIVATE_SHIMS=false

# Ensure module wrapper wins over a broken fixed path or stale activate hook.
if [[ -x "$HOME/.local/bin/mise" ]]; then
	export PATH="$HOME/.local/bin${PATH:+:$PATH}"
fi

export MISE_ALL_COMPILE=false

# Termux: `mise activate` is `modot open lazy` + real mise. That blocks
# bashrc with no output (stderr discarded). The hook also defined a function
# that shadowed the wrapper; skip activate on Android.
if [[ -n "${TERMUX_VERSION:-}${ANDROID_ROOT:-}" ]]; then
	unset -f mise 2>/dev/null || true
elif command -v mise >/dev/null 2>&1; then
	__ws_mise_activate="$(mise activate bash 2>/dev/null)" || __ws_mise_activate=""
	if [[ -n "${__ws_mise_activate}" ]]; then
		eval "${__ws_mise_activate}" 2>/dev/null
	fi
	unset __ws_mise_activate
fi
