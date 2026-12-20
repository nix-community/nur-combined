#!/bin/sh
# Evaluate in restricted mode like NUR, then build every package.
set -e
nix-env -f . -qa '*' --meta --xml --allowed-uris https://static.rust-lang.org --option restrict-eval true --option allow-import-from-derivation true --drv-path --show-trace -I nixpkgs=$(nix-instantiate --find-file nixpkgs) -I ./ >/dev/null
echo eval-ok
nix-build -A unirate-cli
./result/bin/unirate version
