#!/bin/bash
set -e

pending=$(git status --porcelain=v1 --untracked-files=all)
if [[ -z "$pending" ]]; then
    exit 0
fi

if [[ -n "${REPO_AUTO_BACKEND:-}" ]]; then
    "${REPO_AUTO_EXECUTABLE:-repo-auto}" _commit-plan
else
    if ! command -v copilot >/dev/null 2>&1; then
        echo "找不到所需命令：copilot" >&2
        exit 1
    fi

    module_dir=$(dirname -- "${BASH_SOURCE[0]}")
    prompt=$(< "$module_dir/commit_prompt.txt")
    copilot --trust-folder --no-ask-user --disable-builtin-mcps \
        --available-tools='bash,view,grep,glob' \
        --allow-tool='read,shell(git status),shell(git diff),shell(git log),shell(git show)' \
        --allow-tool='shell(git add),shell(git commit)' \
        --deny-tool='shell(git push)' \
        --prompt "$prompt"
fi

pending=$(git status --porcelain=v1 --untracked-files=all)
if [[ -n "$pending" ]]; then
    echo "提交工具执行后仍有未提交的改动，流程已停止。" >&2
    exit 1
fi
