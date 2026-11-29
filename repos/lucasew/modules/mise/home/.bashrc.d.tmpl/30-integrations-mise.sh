# shellcheck shell=bash
# Mise via modot (home lazy tool). Prefer ~/.local/bin/mise from this module.

# Mise shims are symlinks back to the mise binary, so a shim named like a
# wrapper (e.g. shims/modot from a mise-installed modot) can hijack
# `modot`/`mise` and loop. Keep the shims dir out of PATH, both now and
# after `mise activate` re-adds it.
_ws_mise_strip_shims() {
	local shims="$HOME/.local/share/mise/shims"
	local clean=":$PATH:"
	clean="${clean//:$shims:/:}"
	clean="${clean#:}"
	clean="${clean%:}"
	export PATH="$clean"
}

_ws_mise_strip_shims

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
	# `mise activate` prepends the shims dir again; drop it so shims never
	# shadow ~/.local/bin (modot, mise, tools installed by modot).
	_ws_mise_strip_shims
fi
