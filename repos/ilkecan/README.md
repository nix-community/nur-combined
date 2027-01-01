# nur-packages

[![CI check](https://github.com/ilkecan/nur-packages/actions/workflows/ci.yaml/badge.svg)](https://github.com/ilkecan/nur-packages/actions/workflows/ci.yaml)
[![cachix cache](https://img.shields.io/badge/cachix-ilkecan-blue.svg)](https://ilkecan.cachix.org)

https://nur.nix-community.org/repos/ilkecan

## Nixpkgs compatibility

Only unstable/master is supported. CI builds against the input pinned in `flake.lock`, which should be fairly recent. If you detect that one of the derivations is failing on a newer revision/master, please open an issue.

Most of the packages here have PRs to upstream them to Nixpkgs. Once a package is available in the latest stable Nixpkgs release, it is removed from here.
