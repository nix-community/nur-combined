---
status: accepted
date: 2026-12-19
---

# 0002. `pkgs/nur.nix` is the only package list

## Context

`pkgs/default.nix` (the host overlay) and `pkgs/nur.nix` (exported to NUR) each list the custom packages by hand. The copies have drifted: `nur.nix` lacks the `pcre` fix that `dikte-bin` needs, and it builds `mempalace` from a different Python set.

## Options

1. Keep two lists and add a check that compares them.
2. Make `nur.nix` the list, and build the overlay as `import ./nur.nix { pkgs = final; }`.
3. Delete `nur.nix` and stop exporting to NUR.

## Decision

Option 2. A package-specific dependency, such as `pcre1` for `dikte-bin`, is passed in `nur.nix` itself. The overlay adds nothing of its own; a fix that must apply to the whole package set would be added there explicitly, next to the import. The attribute names in `nur.nix` are built with builtins only, because the overlay passes it the final package set.

## Consequences

A new package is added in one place. NUR consumers get the same working derivations as the hosts. The overlay can no longer hold a package-only fix that NUR consumers lack. The Craft apps are listed once, in `craft-apps/apps.nix`.
