# ccstatusline

Status line setup for the ccstatusline tool. Claude Code runs it through `statusLine` in `settings/claude/settings.json`.

| File | Purpose |
| --- | --- |
| `settings.json` | ccstatusline's own config (widgets, layout, colors). |
| `quota.sh` | Custom Command widget that prints the OmniRoute quota left (5h, 7d) for the provider behind the current model. |

## Live file is a symlink

ccstatusline reads `~/.config/ccstatusline/settings.json`. That path is a symlink to this folder's `settings.json`, so an edit here is live at once and `agent-ctrl apply` is not needed for it. To recreate the link:

```sh
ln -sfn ~/Configs/agent-ctrl/settings/claude/ccstatusline/settings.json ~/.config/ccstatusline/settings.json
```

`agent-ctrl apply claude` also renders this folder to `~/.claude/ccstatusline/`. Nothing reads that copy.

`quota.sh` is called as `sh $HOME/.agent-ctrl/settings/claude/ccstatusline/quota.sh`. `~/.agent-ctrl` links to the catalog working tree, so the path stays valid after a clone.
