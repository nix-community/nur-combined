#!/usr/bin/env bash

# Merges the per-system update/<system>/<package> branches pushed by update.sh
# into one update/<package> branch per package, and opens a pull request for it
# on Forgejo that merges once its checks pass.

set -uo pipefail

: "${FORGEJO_TOKEN:?FORGEJO_TOKEN must be set}"
api="${GITHUB_SERVER_URL:?}/api/v1/repos/${GITHUB_REPOSITORY:?}"

# forgejo <method> <path> [json body]: calls the Forgejo API, printing the response
forgejo() {
    local args=(
        --silent --show-error --fail-with-body
        --request "$1"
        --header "Authorization: token ${FORGEJO_TOKEN}"
        --header "Accept: application/json"
    )
    if [[ -n "${3-}" ]]; then
        args+=(--header "Content-Type: application/json" --data "$3")
    fi
    curl "${args[@]}" "${api}$2"
}

# open_pr <branch>: prints the number of the open pull request from branch, if any
open_pr() {
    local page=1 prs number
    while prs=$(forgejo GET "/pulls?state=open&limit=50&page=${page}") && [[ "$(jq length <<< "${prs}")" -gt 0 ]]; do
        number=$(jq -r --arg head "$1" 'first(.[] | select(.head.ref == $head) | .number) // empty' <<< "${prs}")
        if [[ -n "${number}" ]]; then
            echo "${number}"
            return
        fi
        page=$((page + 1))
    done
}

readarray -t branches < <(git for-each-ref --format='%(refname:strip=4)' "refs/remotes/origin/update")
declare -A updates

for branch in "${branches[@]}"; do
    if [[ "${branch}" != *"/"* ]]; then
        continue
    fi

    system=$(echo "${branch}" | cut -d "/" -f 1)
    package=$(echo "${branch}" | cut -d "/" -f 2)

    if [[ -v updates["${package}"] ]]; then
        updates["${package}"]="${updates["${package}"]},${system}"
    else
        updates["${package}"]="${system}"
    fi
done

status=0
for package in "${!updates[@]}"; do
    echo "::group::Updating ${package}"
    # errexit is ignored in conditions, so run the subshell on its own and check its status
    (
        set -e
        git checkout -B "update/${package}"

        IFS="," read -r -a systems <<< "${updates["${package}"]}"

        echo "Getting pr"
        pr=$(open_pr "update/${package}")
        if [[ -n "${pr}" ]]; then
            # don't let the pr merge while its branch is being replaced
            forgejo DELETE "/pulls/${pr}/merge" > /dev/null || true
        fi

        echo "Getting commit message"
        subject=$(git show -s --format=%s "origin/update/${systems[0]}/${package}")
        body=$(git show -s --format=%b "origin/update/${systems[0]}/${package}")
        version=${subject##* }
        title="chore(deps): update ${package} to ${version}"

        echo "Merging changes"
        for system in "${systems[@]}"; do
            git merge -X ours "origin/update/${system}/${package}"
        done

        echo "Pushing changes"
        git push --force origin "update/${package}"

        if [[ -n "${pr}" ]]; then
            echo "Editing pr"
            forgejo PATCH "/pulls/${pr}" "$(
                jq -n --arg title "${title}" --arg body "${body}" '{title: $title, body: $body}'
            )" > /dev/null
        else
            echo "Creating pr"
            pr=$(
                forgejo POST "/pulls" "$(
                    jq -n --arg title "${title}" --arg body "${body}" --arg head "update/${package}" \
                        '{title: $title, body: $body, head: $head, base: "main"}'
                )" | jq -r '.number'
            )
        fi

        echo "Merging pr"
        merge=$(
            jq -n --arg title "${title} (#${pr})" --arg body "${body}" \
                '{
                    Do: "squash",
                    MergeTitleField: $title,
                    MergeMessageField: $body,
                    merge_when_checks_succeed: true,
                    delete_branch_after_merge: true
                }'
        )
        # forgejo refuses to schedule the merge while it's still testing whether the pr is mergeable
        for attempt in {1..12}; do
            if forgejo POST "/pulls/${pr}/merge" "${merge}" > /dev/null; then
                break
            elif [[ "${attempt}" -eq 12 ]]; then
                false
            fi
            sleep 5
        done

        echo "Pruning branches"
        for system in "${systems[@]}"; do
            git push origin --delete "update/${system}/${package}"
        done
    )
    # shellcheck disable=SC2181
    if [[ $? -ne 0 ]]; then
        echo "::error title=Merge failed::Failed to merge updates for ${package}"
        status=1
    fi

    git checkout --force main
    echo "::endgroup::"
done

exit "${status}"
