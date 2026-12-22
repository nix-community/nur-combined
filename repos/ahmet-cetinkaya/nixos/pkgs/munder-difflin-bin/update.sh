#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

update_github_asset HarnessMD/munder-difflin \
	"https://github.com/HarnessMD/munder-difflin/releases/download/v@VERSION@/Munder-Difflin-@VERSION@-linux-x86_64.AppImage"
