#!/bin/bash
set -e

usage() {
    cat <<'HELP'
用法：./auto.sh [--no-push]

由 Copilot 自行分组并使用中文提交，然后推送当前分支。
  --no-push    提交后留在本地
  -h, --help   显示帮助
HELP
}

push=1
for option in "$@"; do
    case "$option" in
        --no-push) push=0 ;;
        -h|--help) usage; exit 0 ;;
        *)
            echo "未知参数：$option" >&2
            usage >&2
            exit 2
            ;;
    esac
done

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
bash scripts/automation/commit_changes.sh
if (( push )); then
    git push
fi
