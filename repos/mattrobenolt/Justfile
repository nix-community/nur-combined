[private]
default:
    @just --list --unsorted

[doc("Format all Nix files with the flake formatter")]
[group("checks")]
fmt:
    nix fmt

[doc("Check flake outputs and formatting")]
[group("checks")]
check:
    nix flake check

[doc("Check GitHub Actions workflows with zizmor and pinact")]
[group("checks")]
check-ci-security:
    zizmor .github/workflows
    pinact run --check

[arg("package", pattern="^[A-Za-z0-9._+-]+$")]
[doc("Build a flake package")]
[group("packages")]
build package:
    nix build ".#{{ package }}"

[arg("package", pattern="^[A-Za-z0-9._+-]+$")]
[doc("Update one package by directory name under pkgs/")]
[group("updates")]
update package:
    ./pkgs/{{ package }}/update.py

[doc("Update benchstat package")]
[group("updates")]
update-benchstat:
    @just update benchstat

[doc("Update Go versions and hashes")]
[group("updates")]
update-go:
    @just update go-bin

[arg("version", pattern="^[0-9][A-Za-z0-9.]*$")]
[doc("Print Go hashes for a release from go.dev, for fromGoRelease")]
[group("updates")]
go-hashes version:
    ./pkgs/go-bin/hashes-for.py {{ version }}

[doc("Update hunk package")]
[group("updates")]
update-hunk:
    @just update hunk

[doc("Update inbox package")]
[group("updates")]
update-inbox:
    @just update inbox

[doc("Update leaf package")]
[group("updates")]
update-leaf:
    @just update leaf

[doc("Update omlx package")]
[group("updates")]
update-omlx:
    @just update omlx

[doc("Update prismacat package")]
[group("updates")]
update-prismacat:
    @just update prismacat

[doc("Update qmd package")]
[group("updates")]
update-qmd:
    @just update qmd

[doc("Update skills-ref package")]
[group("updates")]
update-skills-ref:
    @just update skills-ref

[doc("Update txtar package")]
[group("updates")]
update-txtar:
    @just update txtar

[doc("Update zigdoc package")]
[group("updates")]
update-zigdoc:
    @just update zigdoc

[doc("Update ziglint package")]
[group("updates")]
update-ziglint:
    @just update ziglint

[doc("Update all packages")]
[group("updates")]
update-all: update-benchstat update-go update-hunk update-inbox update-leaf update-omlx update-prismacat update-qmd update-skills-ref update-txtar update-zigdoc update-ziglint
