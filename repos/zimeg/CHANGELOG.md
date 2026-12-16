# Changelog

All notable changes to this project will be documented in this file.

Updates follow a [conventional commit][commits] style and the project is
versioned with [calendar versioning][calver]. Breaking changes sometimes happen
and are noted with a `!` in the message.

## Changes

- feat(pkgs/xurl): package the official cli for requests to the x api 2026-12-16
- build(pkgs/recon): parse process trees with changes of test branchs 2026-06-25
- feat(pkgs/recon): find wrapped claude programs from our own forking 2026-06-24
- fix(pkgs/recon): use a forked development branch to finding session 2026-06-24
- feat(pkgs/recon): package agentic session viewers across tmux panes 2026-06-24
- feat(pkgs/changsets): write entries for updates with a kind program 2026-01-31
- ci(deps): include permissions to write changes to actions on merges 2026-01-10
- build: replace top level system detection with standard environment 2026-01-10
- ci(deps): automerge updates to dependencies that power workflow job 2025-12-16
- fix(pkgs/gon): remove additional build flags during go compilations 2025-12-09
- deps(ci): revert to nix installation matching this package template 2025-12-09
- build(ci): practice best recommendations of permission and versions 2025-08-10
- feat(pkgs/quill): package notarization software matching goreleaser 2025-08-09
- feat(pkgs/jtt-nvim): package a plugin to jump to tests for upstream 2025-05-24
- feat(pkgs/newsflash-nvim): open the selected files front and center 2025-04-03
- chore(pkgs/proximity-nvim): bump the patch number to the latest fix 2024-12-30
- style: format code with the latest linter from upstream nix package 2024-12-29
- feat(pkgs/telescope-git-conflicts-nvim)!: remove for upstream build 2024-10-20
- feat(pkgs/llrt): hash distributed builds of the low latency runtime 2024-10-12
- feat(pkgs/telescope-git-conflicts-nvim): preview conflict in editor 2024-10-05
- chore(pkgs/etime): bump version to 1.1.1 for fixed bugs with 1.21.6 2024-09-09
- chore(pkgs/proximity-nvim): mark the latest tagged version of 0.1.0 2024-08-04
- chore(pkgs/etime): bump version to 1.1.0 which introduces man pages 2024-08-03
- chore(pkgs/etime): bump version from 1.0.1 to the latest 1.0.2 tags 2024-07-14
- fix(pkgs/jurigged): use the matching python version in build inputs 2024-07-07
- feat(pkgs/jurigged): autoreload pythonic scripts fast and with heat 2024-07-07
- ci(fix): push updates to the upstream cache from just macos runners 2024-06-29
- docs: note the required steps for calling whole package derivations 2024-06-29
- feat(pkgs/proximity-nvim): help find the nearest matching file fast 2024-06-29
- ci(fix): build darwin programs on darwin runners to avoid breakings 2024-06-28
- docs: remember flake changes needed to use local package definition 2024-06-28
- ci(fix): attempt to build packages on all systems in spite of fails 2024-06-28
- feat(pkgs/gon): package the program that signs and notarizes darwin 2024-06-28
- build(macos): perform cache builds on both macos and ubuntu runners 2024-06-27
- build(cachix): compile and cache built binaries for faster installs 2024-06-27
- docs: instruct installation of private packages into project flakes 2024-06-27
- feat(pkgs/etime): package an energy aware time command for measures 2024-06-27
- ci(feat): use the determinate systems installer for some flaked nix 2024-06-01
- ci(fix): set the github access token as input to the cachix install 2024-06-01
- build(ci): remove support of deprecated releases and track unstable 2024-06-01
- docs: direct link to the action job that builds and populates cache 2024-06-01
- docs: write references from recent learnings for future maintenance 2024-05-29
- fix(pkgs/zsh-wd): remove some unknown maintainers to pass ci checks 2024-05-26
- feat(pkgs/zsh-wd): initialize the zsh-wd package at a version 0.7.0 2024-05-26
- feat(build): target build support for aarch64 darwin flaked systems 2024-05-26
- feat: configure the nur packages template with replaced boilerplate 2024-05-26

[calver]: https://calver.org
[commits]: https://www.conventionalcommits.org/en/v1.0.0/
