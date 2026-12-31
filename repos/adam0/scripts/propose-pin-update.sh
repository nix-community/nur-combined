# shellcheck shell=bash

# Update the tack pins and open a pull request for them. Runs in a Tangled workflow.
: "${APP_PASSWORD:?secret is not set}"
branch=update-pins
base=origin/$TANGLED_REPO_DEFAULT_BRANCH
repo=$TANGLED_REPO_REPO_DID

git fetch --depth=1 origin "$TANGLED_REPO_DEFAULT_BRANCH"
git checkout -B "$branch" FETCH_HEAD
updates=$(tack update)
echo "$updates"
git add .tack
if git diff --cached --quiet; then
	echo "tack pins are already up to date"
	exit 0
fi

# Turns "nixpkgs: old -> new (ahead)" into a list item.
body=$(sed -nE 's/^([^ ]+): (.+) -> (.+)$/- \1: \2 → \3/p' <<<"$updates")
git commit --message "Update tack pins" --message "${body:-No pin moved to a new version.}"

tg auth login "$TANGLED_REPO_DID" --password-stdin --insecure <<<"$APP_PASSWORD"
tg auth setup-git --repo "$repo"

# Usage: pulls <state> [commit], for pull requests from this branch.
pulls() {
	tg pr list "$repo" --state "$1" --json |
		jq -r --arg branch "$branch" --arg head "${2:-}" \
			'.items[] | select(.sourceBranch == $branch and ($head == "" or .head == $head)).rkey'
}

# Leaves a pull request alone, open or closed, if it has the same updates.
if git fetch --depth=1 origin "$branch" && git diff --quiet FETCH_HEAD HEAD -- .tack; then
	proposed=$(git rev-parse FETCH_HEAD)
	if [[ -n $(pulls open "$proposed")$(pulls closed "$proposed") ]]; then
		echo "these updates were already proposed"
		exit 0
	fi
fi

open=$(pulls open)
git push --force origin "$branch"
if [[ -n $open ]]; then
	tg pr update "$open" --repo "$repo" --head HEAD --base "$base"
	tg pr edit "$open" --repo "$repo" --body "$(git log -1 --format=%b)"
	exit 0
fi
# Tangled can take a moment to see the pushed branch.
for delay in 5 10 20 0; do
	tg pr create --repo "$repo" --head "$branch" --base "$base" --fill && exit 0
	sleep "$delay"
done
exit 1
