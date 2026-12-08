#!/usr/bin/env bash

set -euo pipefail

REPO_NAME='nur'
declare -A GIT_REMOTES=(
    [github]="git@github.com:0x61nas/${REPO_NAME}.git"
    [gitlab]="git@gitlab.com:anelgarhy/${REPO_NAME}.git"
    [codeberg]="ssh://git@codeberg.org/0x61nas/${REPO_NAME}.git"
    [disroot]="ssh://git@git.disroot.org/anas/${REPO_NAME}.git"
    [tangled]="git@tangled.org:anas.tngl.sh/${REPO_NAME}"
    [gitgud]="git@ssh.gitgud.io:anelgarhy/${REPO_NAME}.git"
    [codefloe]="ssh://git@codefloe.com/anas/${REPO_NAME}.git"
)

ok()   { echo -e "DONE: $1"; }
fail() { echo -e "FAIL: $1"; }
info() { echo -e "INFO: $1"; }
warn() { echo -e "WARN: $1"; }

usage() {
    cat <<EOF
Usage: x <command> [args]

Commands:
  push [flags] [branch]     Push branch to all remotes (default: -u aurora)
  push-tags                 Push tags to all remotes
  clean                     Remove untracked files and directories
  setup-remotes             Register all git remotes
  print-remotes             Display configured git remotes
  addons                    Regenerate the Firefox add-on lock file
  help                      Show this help message
EOF
    exit 0
}

error() {
    local arg="${1-}"
    echo -e "Error: unknown command '${arg}'" >&2
    echo "Run 'x help' for usage" >&2
    exit 1
}

print-remotes() {
    for remote in "${!GIT_REMOTES[@]}"; do
        echo "  $remote -> ${GIT_REMOTES[$remote]}"
    done
}

setup-remotes() {
    for remote in "${!GIT_REMOTES[@]}"; do
        if git remote add "$remote" "${GIT_REMOTES[$remote]}" 2>/dev/null; then
            ok "added remote $remote"
        else
            warn "remote $remote already exists"
        fi
    done
}

push() {
    local flags=()
    local skip_remotes=()
    local branch="aurora"
    local i arg skip_value
    local -a parsed_skips=()

    local args=("$@")
    for ((i = 0; i < ${#args[@]}; i++)); do
        arg="${args[i]}"

        case "$arg" in
            -skip|--skip)
                if ((i + 1 >= ${#args[@]})); then
                    echo "error: $arg requires a remote name" >&2
                    return 2
                fi
                skip_value="${args[++i]}"
                IFS=',' read -r -a parsed_skips <<< "$skip_value"
                skip_remotes+=("${parsed_skips[@]}")
                ;;
            -skip=*|--skip=*)
                skip_value="${arg#*=}"
                IFS=',' read -r -a parsed_skips <<< "$skip_value"
                skip_remotes+=("${parsed_skips[@]}")
                ;;
            -*)
                flags+=("$arg")
                ;;
            *)
                branch="$arg"
                ;;
        esac
    done

    [[ ${#flags[@]} -eq 0 ]] && flags=("-u")

    local flag_str="${flags[*]}"
    echo -e "Pushing to all remotes"
    echo -e "  Branch: $branch  Flags: ${flag_str:-(none)}"
    echo

    local ok=true
    local remote skip_remote
    for remote in "${!GIT_REMOTES[@]}"; do
        local skip=false
        for skip_remote in "${skip_remotes[@]}"; do
            if [[ "$remote" == "$skip_remote" ]]; then
                skip=true
                break
            fi
        done

        if $skip; then
            info "skipping $remote"
            continue
        fi

        info "pushing to $remote..."
        if git push "${flags[@]}" "$remote" "$branch"; then
            ok "pushed to $remote"
        else
            fail "failed to push to $remote"
            ok=false
        fi
    done

    echo
    if $ok; then
        ok "all pushes succeeded"
    else
        fail "some pushes failed"
        return 1
    fi
}

push-tags() {
    push "$@"
    echo
    echo -e "Pushing tags to all remotes"
    echo
    local ok=true
    for remote in "${!GIT_REMOTES[@]}"; do
        info "pushing tags to $remote..."
        if git push --tags "$remote"; then
            ok "tags pushed to $remote"
        else
            fail "failed to push tags to $remote"
            ok=false
        fi
    done
    echo
    if $ok; then
        ok "all tag pushes succeeded"
    else
        fail "some tag pushes failed"
        return 1
    fi
}

addons() {
    local script='scripts/update-firefox-addons'

    if [[ ! -x "$script" ]]; then
        fail "'${script}' not found or not executable"
        return 1
    fi

    info "regenerating Firefox add-on lock file"
    if "$script"; then
        ok "firefox add-on lock file regenerated"
        info "review the diff and commit pkgs/firefox-addons/addons.lock.json"
    else
        fail "failed to regenerate the Firefox add-on lock file"
        return 1
    fi
}

clean() {
    echo -e "Cleaning untracked files"
    git clean -ffdx
    ok "clean complete"
}

arg="${1-}"
[[ -z "$arg" ]] && usage
shift

case $arg in
    help|h|--help|-h) usage ;;
    print-remotes|pr) print-remotes ;;
    setup-remotes|sr) setup-remotes ;;
    push|p) push "$@" ;;
    push-tags|pusht|pt) push-tags "$@" ;;
    addons|a) addons ;;
    clean|c) clean ;;
    *) error "$arg" ;;
esac
