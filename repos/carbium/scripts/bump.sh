#!/usr/bin/env bash
# Points pkgs/carbium at a version of the npm package carbium: package.json gets the version, and package-lock.json the
# address and hash of it and of each package it needs. It runs nothing from any package.
# Usage: scripts/bump.sh <version>   (for example 0.2.8)
set -euo pipefail

v="${1:-}"
if [[ ! "${v}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
then
  echo "bump: not a version: '${v}'" >&2
  exit 2
fi
dir="$(cd "$(dirname "${0}")/../pkgs/carbium" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp:?}"' EXIT
cd "${tmp}"
printf '{\n  "name": "carbium-nix",\n  "version": "0.0.0",\n  "private": true,\n  "dependencies": {\n    "carbium": "%s"\n  }\n}\n' "${v}" >package.json
npm install --package-lock-only --ignore-scripts --no-audit --no-fund --registry=https://registry.npmjs.org/
cp package.json package-lock.json "${dir}/"
echo "bump: pkgs/carbium now points at carbium ${v}"
