#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

update_github_asset anefzaoui/misterdownloadmanager \
	"https://github.com/anefzaoui/misterdownloadmanager/releases/download/v@VERSION@/MisterDownloadManager-@VERSION@-linux-x86_64.AppImage"
