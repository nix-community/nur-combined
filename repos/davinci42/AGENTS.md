# NUR package maintenance

## Style and scope

- Prefer concise code, early errors and existing workflows. Avoid speculative
  fallbacks, redundant checks and function splits made only to reduce complexity
  metrics. Preserve security and data-integrity checks.
- In Python scripts, prefer functional pipelines (`tools.maintain.Pipe`,
  `lambda`, `reduce`, dispatch tables) and push filtering/streaming to CLI tools
  (`gh api --jq`, `--output -`) over temp files or intermediate boilerplate.
  Avoid type-checker scaffolding (`cast`, `_ =`, wrapper `Protocol`/`TypedDict`);
  tune noisy rules in `pyrightconfig.json` rather than per-file comments.
- Keep English documentation focused on usage and maintenance; put package
  notes in `pkgs/<name>/README.md`. Diagnose errors from their messages, not
  speculative troubleshooting.
- Keep packages in `pkgs/` and modules in `modules/`. Export through `default.nix`
  and `flake.nix`; module exports must evaluate with `pkgs = null` and use the
  caller's `pkgs`.
- Keep secrets outside the Nix store. Do not change consuming configurations or
  running services unless requested.

## Updates

Load `.agents/skills/nur-package-update/SKILL.md` for updates and upstream checks.
Read the package's `passthru.updateScript` and README; verify the release and
review dependencies, license, platforms and configuration changes.

```sh
nix-shell --run 'just update <name>'
nix-shell --run 'just contract fluxdown-server'
nix-shell --run 'just check <name>'
```

- Declare complete updates in `passthru.updateScript` (`nix-update-script` for
  simple updates). Do not add maintenance metadata or implicit follow-up hooks.
  Custom scripts must complete all updates and honor `NUR_DETECT_VERSION=1` for
  read-only detection.
- Refresh hashes for every supported source. Review configuration semantics with
  upstream schemas/parsers and regenerate contracts with their tools, not by hand.
  Never bypass failed checks.

## Validation

Validate packaging and repository logic, including build, dependency and import
checks.

```sh
NIXPKGS_ALLOW_UNFREE=1 nix-shell --run 'just check-all'
nix-shell --run 'just lint'
git diff --check
```

Require zero basedpyright errors and warnings. Review the full diff, including new
files. Report passed checks and untested scope; builds cover the current platform.

## Git

Load `.agents/skills/clean-main-workflow/SKILL.md` for commits, PRs and history
changes. Keep linear history on `main`. Do not commit, push or rewrite published
history unless requested; use `--force-with-lease` for authorized rewrites.

Use `pkg-name: old-ver -> new-ver` for updates, `chore(flake): update nixpkgs`
for `flake.lock` updates, and English Conventional Commit titles otherwise,
under 72 characters. Keep release notes out of READMEs.

After publishing changes to `main`, refresh the [NUR index](https://nur-update.nix-community.org/):

```sh
curl -X POST 'https://nur-update.nix-community.org/update?repo=davinci42'
```
