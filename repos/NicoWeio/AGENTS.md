## Conventions

- Follow [Nixpkgs best practices](https://nixos.org/manual/nixpkgs/unstable/#chap-pkgs) for package definitions and updates.
- Use Nixpkgs-style package commit subjects, such as `package-name: init at version`, `package-name: old-version -> new-version`, and `package-name: short description`.
- Put package-specific usage and maintenance documentation in the package subdirectory's `README.md`. Link to it from the root package list when applicable.

## Before packaging

Search for existing packages and relevant prior work in
- [Nixpkgs](https://search.nixos.org/packages)
- [flakes](https://search.nixos.org/flakes)
- [NUR](https://nur.nix-community.org/)

Equivalent machine-readable searches are fine.

## Adding packages

- Reuse dependencies from Nixpkgs when available.
  Package missing dependencies as needed and keep them private to the package unless explicitly asked to expose them.
- Support both stable and unstable channels listed in `.github/workflows/build.yml`.
  Do not downgrade either channel or change dependency versions used by other packages to make a new package build.
- Use substitutes from `cache.nixos.org` for heavyweight dependencies such as PyTorch.
  Check availability for the resolved derivation on each supported channel before starting a build that could compile the dependency from source.
- Keep patches small and focused.
  Prefer upstream fixes or backports and record their source when available.
- Verify that the package builds on both supported channels and run a quick smoke test that exercises its normal entry point.
  Report which checks ran.
  Offer to run larger tests when available.
- If a package cannot meet these requirements, stop work on that package and report the specific blocker.

## Maintenance

- Keep our packages up to date with upstream releases; dependencies should follow Nixpkgs when possible.

## Nitpicks

- Keep package entries alphabetical in the README and in flat package lists where the order has no functional meaning.
