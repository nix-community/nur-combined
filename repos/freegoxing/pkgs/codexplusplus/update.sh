#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

curl_auth=()
if [[ -n ${GITHUB_TOKEN:-} ]]; then
	curl_auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
fi
if release=$(curl -sSL --fail-with-body --connect-timeout 15 --max-time 60 "${curl_auth[@]}" \
	'https://api.github.com/repos/BigPizzaV3/CodexPlusPlus/releases/latest'); then
	:
else
	status=$?
	printf 'GitHub release API response: %s\n' "$release" >&2
	exit "$status"
fi
NEW_VERSION=$(jq -er '.tag_name | ltrimstr("v")' <<<"$release")
if [[ ! $NEW_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
	echo "Invalid upstream version: $NEW_VERSION" >&2
	exit 1
fi
if [[ -n ${UPDATE_NIX_OLD_VERSION:-} && $NEW_VERSION != "$UPDATE_NIX_OLD_VERSION" &&
	$(printf '%s\n%s\n' "$NEW_VERSION" "$UPDATE_NIX_OLD_VERSION" | sort -V | head -n 1) == "$NEW_VERSION" ]]; then
	echo "Refusing to downgrade from $UPDATE_NIX_OLD_VERSION to $NEW_VERSION" >&2
	exit 1
fi
asset="CodexPlusPlus-$NEW_VERSION-linux-amd64.deb"
jq -e --arg asset "$asset" '[.assets[] | select(.name == $asset)] | length == 1' <<<"$release" >/dev/null
exec nix-update "$UPDATE_NIX_ATTR_PATH" --version "$NEW_VERSION"
