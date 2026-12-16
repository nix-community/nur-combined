# Adding and maintaining packages

## Directory contract

```text
pkgs/
  my-package/
    default.nix
    update.sh      # executable
    ...            # patches, auxiliary sources or version metadata
```

`pkgs/default.nix` is the registry. It discovers immediate directories containing
`default.nix`. It excludes files, symlinks and directories without a package
expression. Names must match `[A-Za-z0-9][A-Za-z0-9._+-]*`; `lib`, `modules` and
`overlays` and the compatibility alias `rimsort` are reserved. Use the directory name as the canonical attribute name,
even when `pname` differs. Compatibility aliases belong in `overlays/default.nix`,
not in the registry or CI.

The NUR entry point, flake, overlay, CI and updater all use this convention.
**Do not add a separate list or workflow case when adding a package.**

## Package expression

Use `callPackage` arguments and a version-linked source:

```nix
{ lib, stdenv, fetchFromGitHub }:
stdenv.mkDerivation (finalAttrs: {
  pname = "my-package";
  version = "1.2.3";
  src = fetchFromGitHub {
    owner = "owner";
    repo = "project";
    tag = "v${finalAttrs.version}";
    hash = "sha256-..."; # actual hash, never leave a placeholder
  };
  # build/install inputs and phases...
  meta = {
    description = "A short description";
    homepage = "https://github.com/owner/project";
    license = lib.licenses.mit; # verify upstream; do not guess
    platforms = [ "x86_64-linux" ];
    mainProgram = "my-package";
  };
})
```

Always link the tag/revision to the version, or track both together in a custom
updater. A hardcoded old `src.rev` with a newer `version` can make `nix-update`
report success while still shipping old code. Branch-only upstreams can use
`nix-update --flake my-package --version=branch` instead.

Declare only supported `meta.platforms`. The flake exposes supported packages
and `checks`; automated compilation currently covers **x86_64-linux only**.
The pin does not support Intel macOS, so that system is not exported. A package
marked `meta.broken = true` or unsupported is explicitly listed as skipped in
the CI manifest/summary, not falsely reported as a successful build.

## Updater

For a conventional tagged upstream:

```bash
#!/usr/bin/env bash
set -euo pipefail
nix-update --flake my-package
```

```console
chmod +x pkgs/my-package/update.sh
```

The updater runs from the repository root with `nix-update`, Nix, curl, jq,
Python and standard runner utilities available. It must:

- change files **only within its own package directory**;
- update the version, source hash and secondary hashes (e.g. `vendorHash`)
  consistently; `nix-update` handles common fetchers automatically;
- finish without changes if already current;
- return nonzero if it cannot reliably check or update the package;
- never commit, push, install, activate a system or write secrets.

A package may also delegate to a build recipe that upstream maintains in its own
repository, keeping only the pin here. `pig` does this: it evaluates
`nix/package.nix` from the fetched source with our nixpkgs, so upstream's runtime
wrappers, license files and install checks arrive without a copy that drifts.
`nix-update` cannot move such a pin (the version lives in the fetched source), so
the package owns a small updater. `builtins.fetchTarball` fetches the pinned
recipe during evaluation without import-from-derivation, which can otherwise
break unrelated updaters on a cold runner. Use
`nix store prefetch-file --unpack --json` for the unpacked tree hash. When the
imported recipe carries its own `vendorHash`, keep one here and pass it into the
recipe: upstream's copy can lag behind its own `go.mod` bumps, and the updater
can read ours by building once with a placeholder and taking the hash from the
mismatch report.

That package follows upstream's default branch rather than its releases: the pin
is a commit, the date that commit carries and the source hash, and the version is
`<release line from the source>-unstable-<commit date>` (the release line comes
from upstream's own version constant, so a release bump needs no change here).
The updater is a no-op while the branch head is the pinned commit and refuses to
move to an older commit date.

Use a custom script for unusual upstreams (NMSSaveEditor, RimSort release assets,
non-sortable bbport versions, StoryForge's coupled Cargo/Bun artifacts). A strict
wrapper may use `exec python3 -B "$script_dir/update.py" "$@"` with a real sibling
helper; preflight recognizes this delegation. Choose an explicit stable/prerelease policy.
Do not claim an asset exists merely because a release/tag exists.

The orchestrator preflights all packages, applies a 900-second timeout per
updater, and restores the whole package directory on failure. It continues
other packages. It writes `update_failures` and `successful_updates` counters to
`GITHUB_OUTPUT`; the workflow creates a PR for successful changes first and then
marks incomplete checks failed. The counters count updater executions, including
successful no-op checks, not the number of changed files.

Add a row for every new package to the README package table, leaving the
Version cell empty, then run `python3 -B scripts/readme-versions.py --write`.
The update workflow refreshes that column with each update PR, and CI fails if
it is stale or lists a different set of packages than the registry.

Package updates never silently advance `flake.lock`. `flake.lock` changes only
through a pull request (the weekly `flake-update.yml` PR or a manual one) whose
full package build must pass; `main` is protected for administrators too.

.NET packages (`buildDotnetModule`) must use binary toolchains
(`dotnetCorePackages.sdk_*-bin` / `runtime_*-bin`) and be listed in
`scripts/refresh-dotnet-deps.sh`. The lock-update PR regenerates their
`deps.json` for the new SDK automatically. A package must survive any nixpkgs
.NET state: it drops upstream's exact SDK pin (nixpkgs may pin a release
candidate of the required band) and keeps `deps.json` exactly as `fetch-deps`
writes it, with the SDK used as shipped: `fetch-deps` leaves out the packs that
SDK already provides, so a hand-edited lock or an SDK with overridden packs
breaks either `configureNuget` (duplicate pack) or the offline restore (missing
pack). CI rejects
in seconds any build plan that would compile a compiler or SDK from source
(`scripts/check-build-plan.py`);
only a manual dispatch with `allow_heavy_builds` overrides it.
The independently defined CachyOS packages keep source/config/patch metadata in
`pkgs/<kernel>/source.json`; their version-only updater reads CachyOS directly.
Their shared recipe and deliberately separate nixpkgs pin live in `lib/cachyos/`.
Changing that toolchain pin is also a manual maintenance action, never a daily
updater side effect. See [the kernel recipe notes](../lib/cachyos/README.md).

## Licenses and public cache

`lib/ci-policy.nix` separates **building** from **redistribution**:

- Every supported, non-broken package is built, even if unfree or
  `preferLocalBuild = true`. Exception: `meta.ciBuild = false` (currently the
  CachyOS latest v3 kernel) is built out of band by `kernel.yml`, on the
  self-hosted builder; `build.yml` neither builds nor publishes it.
- For each `meta.license` entry, an explicit `redistributable` boolean wins;
  otherwise `free == true` permits publication. Every entry must allow it.
- Empty/missing metadata, unknown strings, nonfree/nonredistributable entries
  fail closed: build yes, public cache no.
- `preferLocalBuild` is a scheduling preference, **not a licensing restriction**.
- All outputs of an eligible package are published, not only `out`.

Declare the real upstream license using nixpkgs license objects. Include all
applicable bundled-code restrictions. In particular, a free wrapper does not
make proprietary bundled contents redistributable. Metadata is the maintainer's
assertion of permission, not an automated legal audit; satisfy notices and
corresponding-source obligations where required. `cachix push` transfers runtime
closures, so dependencies also must be redistributable. Never mislabel a package
or dependency merely to make it upload. NMSSaveEditor currently stays unfree and
is built for validation but never explicitly sent to the public cache.

Publication is automatic, but only from a trusted `main` run, after the offline
tests pass. The helper cross-checks built outputs against the manifest and verifies
public narinfo `StorePath` values. PRs/updaters have no Cachix write token.

Publication granularity follows the shape of the revision (`build.yml` compares
the commit with its parent; `scripts/build-ci.sh` applies the decision):

- `flake.lock`/`flake.nix` are shared by every package, so a commit that moves
them is published **all-or-nothing**: one failing package means nothing is pushed.
  An unknown revision shape (no parent commit) counts as a shared change.
- A **package-only** commit publishes exactly the packages that built, so one
  broken package does not hold back the rest of the cache. The run still fails and
  the `cache` branch only advances for a commit whose whole build succeeded.

Package updates are per package in the same way — one pull request per package:

- `scripts/update-packages.sh` restores only the failing updater's directory and
  keeps the remaining updates.
- `scripts/revert-broken-updates.sh` then builds every changed package and rolls
  back the ones that do not build (including a plan that would compile a toolchain
  from source). The rolled-back package keeps the version `main` already has, is
  listed in the run summary, and the next update run retries it.
- `scripts/open-update-prs.sh` opens one `auto-update/<package>` PR per surviving
  update, containing only that package and its README row, with squash auto-merge.
  `build.yml` builds it and `test-gate` gates its merge, so a failing update stays
  behind instead of blocking the others; the merged commit publishes exactly what
  built. An existing open PR for the same package is updated, not duplicated.

Updaters run in a git-less copy of the tree and only their changes are copied back:
`nix-update` re-evaluates the flake from a store copy, and nix 2.35.6 materializes
that copy only for a plain path flake, not for a git flake (it fails with
`opening file /nix/store/...-source: No such file or directory`). Inside the copy,
`git diff -- <file>` (which `nix-update` runs on the file it edits) is answered from
the checkout's history; every other git command is the real one.

A failing updater blocks nothing: the other updates already have their pull
requests. The run still ends red, so a package that silently stopped updating is
noticed; it keeps the version on `main` and the next run retries it.

`main` only merges pull requests that are up to date, so each merged update leaves
the other open update PRs behind. `refresh-update-prs.yml` then re-dispatches the
updater (and the lock update, if its PR is open) on every push to `main` while such
PRs exist; they are rebuilt on the new base and merge one after another.

Public cache misses can still lead consumers to build locally; Cachix
retention/availability and differing consumer nixpkgs are not guaranteed.

## Validate before submitting

```console
# No network/builds: shell and Python regression tests with stubs.
./tests/run-tests.sh

# Nix CLI only, still no downloads or compilation.
python3 -B tests/registry-eval.py

# Evaluation with the locked nixpkgs; may fetch evaluation inputs, no compilation.
nix eval --json --no-write-lock-file .#ci.x86_64-linux.policyTests
nix eval --json --no-write-lock-file .#ci.x86_64-linux.kernelTests
nix eval --json --no-write-lock-file .#ci.x86_64-linux.manifest
nix flake check --no-build --no-write-lock-file

# Actual build (can be expensive; inspect the manifest first).
nix build --no-link --no-write-lock-file '.#packages.x86_64-linux.my-package^*'
```

New files must be Git-visible for a Git-backed flake (stage them deliberately,
or use `path:$PWD#...` for an evaluation-only working-tree check). The manifest
must include the new canonical name with the expected build/cache status.
`tests/registry-eval.py` tests adding an extra directory without editing a list;
`tests/package-policy.nix` tests free, unfree, redistributable, unknown, mixed,
broken, unsupported and `preferLocalBuild` cases.

For an end-to-end updater test, use a disposable checkout. The manual
`Update packages` workflow can select a single package; its eventual auto-merge
still waits for the complete required CI gate.
