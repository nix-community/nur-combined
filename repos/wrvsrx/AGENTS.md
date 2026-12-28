# Repository Guidelines

## Project Structure & Module Organization

This is a personal NUR-style Nix package repository. The root `flake.nix` exposes the overlay, packages, templates, formatter, and NixOS modules. Package expressions live in `pkgs/<name>/default.nix`; related patches stay beside the package, such as `pkgs/fcitx5-rime/restore-ascii.patch`. Shared overlays are under `pkgs/*-overlay/`, NixOS modules are in `nixos/modules/`, and starter flakes are in `templates/`. The `externals/` tree vendors external material and is excluded from normal formatting.

## Build, Test, and Development Commands

- `nix develop`: enter the shell with `nix-update`, `treefmt`, `taplo`, and `nixfmt`.
- `nix flake check`: evaluate outputs and catch broken package/module wiring.
- `nix build .#<package>`: build one exported package, for example `nix build .#djot-tools`.
- `nix eval .#packages.x86_64-linux.<package>.version`: inspect an attribute without building.
- `treefmt`: format Nix and TOML files according to `treefmt.toml`.
- `nix develop . -c -- nix-update --flake <package>`: update a package, then verify it with `nix build .#<package>`.

## Coding Style & Naming Conventions

Use `nixfmt` for `*.nix` files and `taplo format` for TOML; both are run by `treefmt`. Keep Nix expressions small: prefer `callPackage`, explicit inputs, and package-local patches. Package directories and attributes should match existing lowercase or hyphenated names. Maintain source versions, URLs, and hashes in each package expression.

### Package Sources and Snapshot Versions

Prefer `fetchFromGitHub` for package sources hosted on GitHub, including forks. For unreleased snapshots, pin `rev` to the full commit SHA and set `version` to `<base-release>-unstable-YYYY-MM-DD` (for example, `26.04-unstable-2026-11-28`). Use the pinned commit's committer date (`git show -s --format=%cs <rev>`), not the packaging date. Update the date and verify the source hash whenever advancing the pin. Tagged releases keep their release version.

### Patch Sources

When adding a patch hosted on GitHub, prefer `fetchpatch` with a GitHub Compare Diff URL ending in `.diff`. For patches covering multiple commits from a tag on a linear branch, use `https://github.com/<owner>/<repo>/compare/<tag>~<count>..<tag>.diff`; `~<count>` walks back that many first-parent commits (for example, `<tag>~3..<tag>`). Use a tag-to-tag range such as `<base-tag>..<target-tag>` when both endpoints are known. Reserve `^<parent-number>` for selecting a specific parent of a merge commit: unlike `~<count>`, it does not mean “the Nth previous commit.” Prefer `.diff` over `.patch` because a compare range can combine multiple commits, reducing the chance of conflicts when the patch is applied. If the repository is maintained in a personal fork, prefer this tag-based diff form over a manually copied patch or a commit-only URL, because the range is stable and remains easy to audit. Record the resulting fixed-output `hash` alongside the URL.

### Fork Overrides, Workarounds, and Pins

Only put reusable, free (`allowUnfree = false`) packages and overlays here; temporary upstream `nixpkgs` regressions belong in `~/Documents/flake-fork` so `git rebase` retires them automatically. When customizing an upstream package, prefer keeping upstream `src` and appending `patches` whenever lockfiles (`Cargo.lock`, `package-lock.json`, etc.) do not change, so upstream updates apply automatically and fail on hunk conflicts. Whenever an override replaces `src` (including long-term personal forks such as `neovim-unwrapped`, `niri`, or `xclip`), pins a version, or applies a `markUnbroken` / attribute workaround that does not fail naturally on upstream updates, guard it with an explicit `assert lib.assertMsg ...` checking the upstream `version` or `meta.broken` state so future upstream bumps fail loudly instead of being silently masked.

## Testing Guidelines

There is no separate test suite. For an isolated package change, run `nix build .#<package>` for each changed derivation; a full `nix flake check` is not required. Run `nix flake check` when changing shared package wiring, overlays, flake outputs, templates, or NixOS modules. For formatter-only changes, run `treefmt`. When changing overlays, build or evaluate an attribute from the affected set, such as `.#python3Packages.<name>`.

## Commit & Pull Request Guidelines

Recent history uses concise Conventional Commit-style messages with scopes, especially version bumps: `feat(pkgs/djot-tools): 0.17.0 -> 0.18.0`. Use `<type>(<scope>): <summary>`, with scopes such as `pkgs/<name>`, `nixos`, `templates`, or `flake`. Prefer `feat` for package additions and bumps, `fix` for corrections, `chore` for maintenance, and `docs` for docs-only changes. Keep the subject under about 72 characters and omit a trailing period. For version updates, write `old -> new`; for multi-part changes, add a short body explaining why. Pull requests should describe the changed package or module, list commands run, and link upstream releases or issues.

## Agent-Specific Instructions

Keep edits narrowly scoped. Avoid modifying vendored `externals/` content unless the task explicitly requires it. Before changing a derivation, inspect its current build style and preserve local patterns.
