#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

update_github_asset yusufipk/dikte \
	"https://github.com/yusufipk/dikte/releases/download/v@VERSION@/Dikte-@VERSION@-x86_64.AppImage"
