set positional-arguments

default:
    @just --list

build package:
    nix build -f . "$1" --no-link

lint:
    #!/usr/bin/env bash
    set -euo pipefail
    nix_files=()
    while IFS= read -r f; do [[ -f "$f" ]] && nix_files+=("$f"); done < <(git ls-files -co --exclude-standard '*.nix')
    py_files=()
    while IFS= read -r f; do [[ -f "$f" ]] && py_files+=("$f"); done < <(git ls-files -co --exclude-standard '*.py')
    sh_files=()
    while IFS= read -r f; do [[ -f "$f" ]] && sh_files+=("$f"); done < <(git ls-files -co --exclude-standard '*.sh')
    nixfmt --check "${nix_files[@]}"
    statix check .
    deadnix --fail .
    ruff check "${py_files[@]}"
    basedpyright --pythonpath "$(command -v python3)" --level warning "${py_files[@]}"
    shellcheck "${sh_files[@]}"

check package:
    nix-instantiate --eval --strict --json tools/update-info.nix --argstr root "$PWD" --argstr name "$1" >/dev/null
    nix build -f . "$1" --no-link
    just lint

check-all:
    #!/usr/bin/env bash
    set -euo pipefail
    pkgs=()
    while IFS= read -r p; do pkgs+=("$p"); done < <(
      nix eval --impure --json --expr 'builtins.attrNames (builtins.getFlake (toString ./.)).packages.${builtins.currentSystem}' | jq -r '.[]'
    )
    for p in "${pkgs[@]}"; do
      nix-instantiate --eval --strict --json tools/update-info.nix --argstr root "$PWD" --argstr name "$p" >/dev/null
    done
    nix build -f . "${pkgs[@]}" --no-link
    just lint

update package version="":
    bash tools/update.sh update "$1" "${2:-}"

check-updates *args:
    bash tools/update.sh check-updates "$@"

contract package="fluxdown-server":
    python3 "pkgs/$1/update-settings.py" --check
