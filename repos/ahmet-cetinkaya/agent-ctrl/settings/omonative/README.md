# OmO Native configuration

Canonical source: `~/Configs/agent-ctrl/settings/omonative/omo.jsonc`.

`~/.config/opencode/.omo/omo.jsonc` (reached as `~/.omo/omo.jsonc`) is a symlink to it, so edits apply immediately and `agent-ctrl apply` does not copy it. Everything else under `~/.omo/` is live runtime state and must never be replaced by a symlink or overwritten.

The file keeps omo's defaults: no category, profile or model pins, and telemetry off. Connect providers with `/login <provider>` and omo resolves its builtin category chains.

Existing backups remain at `~/.omo/omo.jsonc.bak-*`. To roll back, restore a backup as `~/.omo/omo.jsonc`.

Validate the file after editing:

`npx --yes prettier "$HOME/Configs/agent-ctrl/settings/omonative/omo.jsonc" >/dev/null && echo "Valid JSONC"`

See `agent/README.md` for the live agent directory.
