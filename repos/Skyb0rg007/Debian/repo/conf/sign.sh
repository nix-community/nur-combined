#!/bin/sh
# Called by reprepro (SignWith: !sign.sh) as:
#   sign.sh <Release> <InRelease or ""> <Release.gpg or "">
# Signs with the secret key in $APT_SIGNING_KEY, using any Stateless OpenPGP
# implementation (sqop by default), so there is no keyring to set up.
set -eu

: "${APT_SIGNING_KEY:?must hold the archive signing key}"
sop="${SOP:-sqop}"

[ -z "$2" ] || "$sop" inline-sign --as=clearsigned @ENV:APT_SIGNING_KEY < "$1" > "$2"
[ -z "$3" ] || "$sop" sign @ENV:APT_SIGNING_KEY < "$1" > "$3"
