#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

update_github_asset lbjlaq/Antigravity-Manager \
	"https://github.com/lbjlaq/Antigravity-Manager/releases/download/v@VERSION@/Antigravity.Tools_@VERSION@_amd64.deb"
