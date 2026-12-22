# Updates and CI

## Daily updates

The `Update` workflow runs every day and can also be started by hand. It updates
`flake.lock` first, then each package in turn. For each target it:

1. Prepares the update on the latest `main`. If nothing is new, it stops here. An
   update that changes files outside its own target is refused.
2. Checks the exact change without write access to the repository. A
   `flake.lock` update checks every package, on x86_64 only.
3. Commits the change and pushes it directly to `main`.

The push fails if `main` changed during the checks. In that case, start the
`Update target` workflow for that package or `flake.lock`, or wait for the next
day. GitHub's **Re-run failed jobs** reuses the old commit, so it fails again.

The repository must allow workflows to push to `main`. These pushes do not start
other workflows. NUR checks for new commits every hour.

GD Stash is the exception and is [updated by hand](gdstash.md).

## Checks

A check runs the package's updater tests, builds it with the nixpkgs in
`flake.lock`, and runs its smoke test. Tests and smoke tests are optional: they
are `test_*.py` and `smoke-test.py` in the package's directory.

Smoke tests run outside the Nix build sandbox because they start FHS
environments. They need a host that allows unprivileged user namespaces.

## Running them locally

From the repository root:

```sh
scripts/update-package lunar-tear
scripts/check-package lunar-tear
```

`update-package` changes the working tree and does not commit.

## Adding a package to the updates

Give the package a `passthru.updateScript` and add its name to the list in
`.github/workflows/update.yml`.

## Builds

The `Build` workflow runs on pull requests, on pushes to `main`, and daily. It
builds the free packages against the current `nixos-unstable` instead of
`flake.lock`, because NUR users bring their own nixpkgs. On `main`, it then asks
NUR to update right away.

Pull requests and pushes also check the unfree packages, except RPCS3, which
takes about 40 minutes to build and is only checked by updates.

There is no public binary cache, so users build the packages themselves.
