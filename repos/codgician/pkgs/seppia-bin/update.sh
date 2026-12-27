#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl nix-update

set -euo pipefail

# On its own, nix-update also picks up tags, which upstream pushes hours before
# the archives exist. This redirect leads to the newest published release.
latest=$(curl -fsSLo /dev/null -w '%{url_effective}' https://github.com/sfumato-ai/seppia/releases/latest)

# nix-update only knows the archive in `src`; the others have to be named.
exec nix-update seppia-bin \
    --version "${latest##*/v}" \
    --custom-dep cu128Archive \
    --custom-dep dashboard
