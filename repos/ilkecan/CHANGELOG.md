# Changelog

Backwards-incompatible changes, by commit date. Later changes that make an entry outdated are listed too.

## 2027-01-01

- `archi` has been added back.

## 2026-12-31

- `scopebuddy` has been removed because Nixpkgs has included it since version 26.11. Replace `pkgs.nur.repos.ilkecan.scopebuddy` with `pkgs.scopebuddy`.
- `wl-find-cursor` has been removed because Nixpkgs has included it since version 26.11. Replace `pkgs.nur.repos.ilkecan.wl-find-cursor` with `pkgs.wl-find-cursor`.
- `zellij-autolock` has been removed because Nixpkgs has included it since version 26.11. Replace `${pkgs.nur.repos.ilkecan.zellij-autolock}/share/zellij/plugins/zellij-autolock.wasm` with `${pkgs.zellijPlugins.autolock}`.
- `zellij-workspace` has been removed because Nixpkgs has included it since version 26.11. Replace `${pkgs.nur.repos.ilkecan.zellij-workspace}/share/zellij/plugins/zellij-workspace.wasm` with `${pkgs.zellijPlugins.workspace}`.

## 2026-12-16

- The Home Manager option `programs.scopebuddy.commandPrefix` and its counterparts in `profiles` and `apps` have been removed because ScopeBuddy has no such setting. Prepend the command to `$command` in `extraConfig` instead. For example, replace `commandPrefix = [ "gamemoderun" ];` with `extraConfig = ''command="gamemoderun $command"'';`.

## 2026-12-14

- `lib.writeNushellScript` has been removed. Use `pkgs.writers.writeNu`, which checks the script with `nu-check` since https://github.com/NixOS/nixpkgs/commit/772d673fc0f701bc1eda79ef9a3f79c78041ae33. For example, replace `lib.writeNushellScript pkgs name text` with `pkgs.writers.writeNu name text`.

## 2026-12-07

- `lib.nixosUtils` has been replaced by `lib.mkNixosUtils`, a function that takes the path of nixpkgs. For example, replace `lib.nixosUtils.escapeSystemdExecArgs` with `(lib.mkNixosUtils pkgs.path).escapeSystemdExecArgs`.

## 2026-12-05

- `lib.importTree` now applies `entryFilter` in subdirectories too. Before, it only applied to the entries of `root`.

## 2026-11-24

- `lib.callExpression`, `lib.callPackage'` and `lib.writeNushellScript` now take `pkgs` as their first argument. For example, replace `lib.callPackage' ./package.nix` with `lib.callPackage' pkgs ./package.nix`.

## 2026-11-21

- The packages `archi`, `keyguard` and `kunkun` have been removed.

## 2026-08-31

- The flake now only has outputs for `aarch64-darwin`, `aarch64-linux` and `x86_64-linux`. Before, it had outputs for every system in nixpkgs's `lib.systems.flakeExposed`. On other systems, use NUR or `overlay.nix`.
