# Update the tack pins and open a pull request for them. Runs in a Tangled workflow.
: "${APP_PASSWORD:?secret is not set}"
branch=update-pins
repo=$TANGLED_REPO_REPO_DID

git fetch --depth=1 origin "$TANGLED_REPO_DEFAULT_BRANCH"
git checkout -B "$branch" FETCH_HEAD
updates=$(tack update | tee /dev/stderr)
git add .tack
if git diff --cached --quiet; then
  echo "tack pins are already up to date"
  exit 0
fi

# Turns "nixpkgs: old -> new (ahead)" into a list item.
body=$(sed -nE 's/^([^ ]+): (.+) -> (.+)$/- \1: \2 → \3/p' <<<"$updates")
git commit --message "Update tack pins" --message "${body:-No pin moved to a new version.}"

# Leaves a pull request alone, open or closed, if it has the same updates.
if git fetch --depth=1 origin "$branch" && git diff --quiet FETCH_HEAD HEAD -- .tack; then
  echo "these updates were already proposed"
  exit 0
fi

tg auth login "$TANGLED_REPO_DID" --password-stdin --insecure <<<"$APP_PASSWORD"
tg auth setup-git --repo "$repo"

open=$(tg pr list "$repo" --state open --json |
  jq -r --arg branch "$branch" '[.items[] | select(.sourceBranch == $branch)][0].rkey // empty')
git push --force origin "$branch"
if [[ -n $open ]]; then
  tg pr update "$open" --repo "$repo" &&
    tg pr edit "$open" --repo "$repo" --body "$(git log -1 --format=%b)"
else
  tg pr create --repo "$repo" --head "$branch" \
    --base "$TANGLED_REPO_DEFAULT_BRANCH" --fill
fi || {
  # Without the branch, the next run tries again.
  git push origin --delete "$branch"
  exit 1
}
