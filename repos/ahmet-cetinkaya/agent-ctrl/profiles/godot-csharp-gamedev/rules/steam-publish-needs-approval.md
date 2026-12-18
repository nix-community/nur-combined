# Steam: the user approves every upload and release

This rule is always loaded. It limits the `steam-publish` skill.

- You may write `.vdf` build scripts, run `check_steam_build.py`, and do a Preview build check that uploads nothing.
- Do not run `steamcmd` with `+login` or `+run_app_build` for a real upload. Do not set or change a branch with `SetLive`.
- Do not read, create or change `config.vdf`, a Steam password, or a Steam Guard code. Do not ask the user to paste one into the chat.
- When a real upload or a branch change is the next step, show the user the exact command. Run it only after the user approves that exact command.
- A build that reaches a beta branch is visible to every owner of that branch and is hard to undo. Treat it as a public release.
