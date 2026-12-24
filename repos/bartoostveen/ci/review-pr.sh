#!/usr/bin/env nix-shell
#!nix-shell -i bash -p bash
# shellcheck shell=bash

# Review a Forgejo pull request in the style of nixpkgs-review: build the
# derivations that changed between the PR's merge base and its head, report
# them, and open a shell containing the results.
#
# This intentionally runs under a nix-shell shebang so that `nix` is available
# from the host, then re-executes itself in a `nix shell --inputs-from .`
# environment to use the same nixpkgs revision as the repository's flake.

set -euo pipefail

script_dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "${NIX_PACKAGES_REVIEW_REEXEC:-}" ]]; then
  export NIX_PACKAGES_REVIEW_REEXEC=1
  exec nix shell --inputs-from "$script_dir/.." \
    nixpkgs#{bash,coreutils,curl,forgejo-cli,git,gnused,jq,nix-eval-jobs} \
    --command bash "$script_dir/${BASH_SOURCE[0]##*/}" "$@"
fi

repo_root="$(git -C "$script_dir" rev-parse --show-toplevel)"

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

repo_git() { git -C "$repo_root" "$@"; }
resolve() { repo_git rev-parse --verify "$1^{commit}"; }
strip_ansi() { sed -E $'s/\x1b\\[[0-9;]*[[:alpha:]]//g'; }

# Escape stdin into a collapsible block. The blank line keeps blank lines in
# the log from ending the HTML block and being rendered as Markdown.
details() {
  local text
  text="$(tail -n 20 | strip_ansi | jq -Rrs @html)"
  printf '<details>\n<summary>%s</summary>\n\n<pre>%s</pre>\n</details>\n' "$1" "$text"
}

# `fj` can't report the merge base or submit reviews, so use the Forgejo API
# with the token that `fj` stored. POST reads the request body from stdin.
forgejo_api() {
  local method=$1 path=$2 url host repo token keys
  url="$(repo_git remote get-url "$remote")" || return 1
  [[ "$url" =~ ^[^@/]+@([^:/]+):(.+)$ ||
    "$url" =~ ^[a-z]+://([^@/]+@)?([^/]+)/(.+)$ ]] || return 1
  # The last two capture groups are host and repository in both patterns.
  host=${BASH_REMATCH[-2]}
  repo=${BASH_REMATCH[-1]%/}
  repo=${repo%.git}

  # OAuth tokens expire, possibly during a long build; any `fj` call renews it.
  fj pr -R "$remote" view "$pr" </dev/null >/dev/null 2>&1 || true

  local -a args=(-sS --fail-with-body -X "$method")
  keys="${XDG_DATA_HOME:-$HOME/.local/share}/forgejo-cli/keys.json"
  token="$(jq -r --arg host "$host" '.hosts[$host].token // empty' "$keys" 2>/dev/null)" || true
  [[ -z "$token" ]] || args+=(-H "Authorization: token $token")
  [[ "$method" != POST ]] || args+=(-H "Content-Type: application/json" --data-binary @-)

  curl "${args[@]}" "https://$host/api/v1/repos/$repo/$path"
}

usage() {
  cat <<'EOF'
Usage: ci/review-pr.sh [OPTIONS] [PR]

Build every derivation changed between the merge base and head of a pull
request, report the results, and open a shell with the built packages.

Provide a PR number, or both --base and --head.

Options:
  -r, --remote REMOTE     Git remote pointing at Forgejo (default: origin)
  -s, --system SYSTEM     System to evaluate (default: the current system)
  -a, --attr ATTR         Flake attribute to evaluate (default: hydraJobs.<system>)
  -j, --jobs N            Maximum number of parallel builds (default: nproc)
      --base REF          Override the base git ref
      --head REF          Override the head git ref
      --additional-package PKG  Additional package to build (repeatable)
      --print-result      Print the Markdown report
      --post              Post the report on the PR as a review comment
      --review            Post the report as an approval or a change request
      --no-shell          Don't open a shell with the built packages
  -h, --help              Show this help

Exits with status 1 if anything failed to evaluate or build.
EOF
}

pr="" remote=origin system="" attr="" jobs="$(nproc)"
base_override="" head_override=""
additional_packages=()
print_result=0 post=0 review=0 shell=1
command_line="ci/review-pr.sh${*:+ $*}"

while (( $# > 0 )); do
  case "$1" in
    -h | --help) usage; exit 0 ;;
    -r | --remote) remote=${2:?missing value for $1}; shift ;;
    -s | --system) system=${2:?missing value for $1}; shift ;;
    -a | --attr) attr=${2:?missing value for $1}; shift ;;
    -j | --jobs) jobs=${2:?missing value for $1}; shift ;;
    --base) base_override=${2:?missing value for $1}; shift ;;
    --head) head_override=${2:?missing value for $1}; shift ;;
    --additional-package) additional_packages+=("${2:?missing value for $1}"); shift ;;
    --print-result) print_result=1 ;;
    --post) post=1 ;;
    --review) review=1 post=1 ;;
    --no-shell) shell=0 ;;
    -*) die "unknown option: $1" ;;
    *)
      [[ -z "$pr" ]] || die "more than one PR number given"
      pr=$1
      ;;
  esac
  shift
done

[[ -z "$pr" || "$pr" =~ ^[0-9]+$ ]] || die "invalid pull request number: $pr"
[[ -n "$pr" || ( -n "$base_override" && -n "$head_override" ) ]] ||
  die "provide a PR number, or both --base and --head"
[[ "$jobs" =~ ^[1-9][0-9]*$ ]] || die "--jobs must be a positive integer"
[[ -n "$pr" ]] || (( !post )) || die "--post and --review require a PR number"

system=${system:-$(nix-instantiate --strict --raw --eval -E 'builtins.currentSystem')}
attr=${attr:-hydraJobs.$system}

# Work out which commits to compare.
base_ref=$base_override head_ref=$head_override merge_base=""

if [[ -n "$pr" ]]; then
  pr_json="$(forgejo_api GET "pulls/$pr")" || die "failed to fetch PR #$pr: $pr_json"
  base_branch="$(jq -r .base.ref <<<"$pr_json")"

  repo_git fetch --quiet --no-tags "$remote" \
    "+refs/heads/$base_branch:refs/remotes/$remote/$base_branch" \
    "+refs/pull/$pr/head:refs/remotes/$remote/pr/$pr/head" ||
    die "failed to fetch PR #$pr from remote '$remote'"

  base_ref=${base_override:-refs/remotes/$remote/$base_branch}
  head_ref=${head_override:-refs/remotes/$remote/pr/$pr/head}

  # Forgejo's merge base stays correct after the PR has been merged.
  if [[ -z "$base_override$head_override" ]]; then
    merge_base="$(jq -r '.merge_base // empty' <<<"$pr_json")"
  fi
fi

base_sha="$(resolve "$base_ref")"
head_sha="$(resolve "$head_ref")"

if [[ -n "$merge_base" ]] && repo_git cat-file -e "$merge_base^{commit}" 2>/dev/null; then
  base_sha=$merge_base
else
  base_sha="$(repo_git merge-base "$base_sha" "$head_sha")" ||
    die "could not find a merge base between '$base_ref' and '$head_ref'"
fi

# Evaluate both sides.
tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/nix-packages-review.XXXXXX")"
cleanup() {
  local side
  for side in base head; do
    repo_git worktree remove --force "$tmpdir/$side" >/dev/null 2>&1 || true
  done
  rm -rf "$tmpdir"
}
trap cleanup EXIT

evaluate() {
  local side=$1 sha=$2
  repo_git worktree add --quiet --detach "$tmpdir/$side" "$sha" ||
    die "failed to create a worktree for $side"
  printf 'Evaluating %s (%s)...\n' "$side" "${sha:0:7}" >&2
  if ! NO_COLOR=1 nix-eval-jobs --flake "$tmpdir/$side#$attr" --workers "$jobs" \
    >"$tmpdir/$side.jsonl" 2>"$tmpdir/$side.log"; then
    printf 'Evaluation of %s failed.\n' "$side" >&2
    return 1
  fi
}

crashed=()
evaluate base "$base_sha" || crashed+=(base)
evaluate head "$head_sha" || crashed+=(head)

# If an evaluation crashed, compare nothing so that nothing is counted or built.
base_jsonl="$tmpdir/base.jsonl" head_jsonl="$tmpdir/head.jsonl"
(( ${#crashed[@]} == 0 )) || base_jsonl=/dev/null head_jsonl=/dev/null
eval_json="$tmpdir/eval.json"
jq -n --slurpfile base "$base_jsonl" --slurpfile head "$head_jsonl" \
  -f "$script_dir/review-pr-compare.jq" >"$eval_json"

# Logs, result links and the report are kept here, as nixpkgs-review does.
if [[ -n "$pr" ]]; then name=pr-$pr; else name=rev-${head_sha:0:12}; fi
out="${XDG_CACHE_HOME:-$HOME/.cache}/nix-packages-review/$name"
rm -rf "$out"
mkdir -p "$out/logs" "$out/results"

mapfile -t removed < <(jq -r '.removed[]' "$eval_json")
mapfile -t eval_failed < <(jq -r '.errors[].attr' "$eval_json")

# Build every changed derivation, at most $jobs at a time.
mapfile -t builds < <(jq -r '.build[] | [.attr, .drvPath, .label] | @tsv' "$eval_json")

if (( ${#crashed[@]} == 0 && ${#additional_packages[@]} > 0 )); then
  extra_json="$(printf '%s\n' "${additional_packages[@]}" | jq -R . | jq -s .)"
  mapfile -t -O "${#builds[@]}" builds < <(
    jq -rn --slurpfile head "$head_jsonl" --argjson extra "$extra_json" --slurpfile eval "$eval_json" '
      ($eval[0].build | map(.drvPath)) as $seen
      | $head as $h
      | $extra[] as $pkg
      | ($h | map(select((.attr // (.attrPath // [] | join("."))) == $pkg)) | first) // empty
      | select(.error == null and (.drvPath as $d | $seen | index($d) | not))
      | [(.attr // (.attrPath // [] | join("."))), .drvPath, (.attr // (.attrPath // [] | join(".")))]
      | @tsv
    ' || true
  )
fi

if (( ${#builds[@]} > 0 )); then
  printf 'Building %d derivation(s) with %d job(s)...\n' "${#builds[@]}" "$jobs" >&2
fi

for i in "${!builds[@]}"; do
  IFS=$'\t' read -r build_attr drv _ <<<"${builds[i]}"
  (( i < jobs )) || wait -n || true
  {
    NO_COLOR=1 nix build --out-link "$out/results/$build_attr" --print-out-paths \
      --log-format raw -L -- "$drv^*" \
      >"$tmpdir/$i.paths" 2>"$out/logs/$build_attr.log" && touch "$tmpdir/$i.ok"
  } &
done
wait

built=() failed=() failed_attrs=() paths=()
for i in "${!builds[@]}"; do
  IFS=$'\t' read -r build_attr _ label <<<"${builds[i]}"
  if [[ -e "$tmpdir/$i.ok" ]]; then
    built+=("$label")
    mapfile -t -O "${#paths[@]}" paths <"$tmpdir/$i.paths"
  else
    failed+=("$label")
    failed_attrs+=("$build_attr")
  fi
done

# Print one report section: emoji, description, then the package names.
html_section() {
  local emoji=$1 what=$2 plural=""
  shift 2
  (( $# > 0 )) || return 0
  (( $# == 1 )) || plural=s
  printf '<details>\n  <summary>%s %d package%s %s:</summary>\n  <ul>\n' "$emoji" $# "$plural" "$what"
  printf '    <li>%s</li>\n' "$@"
  printf '  </ul>\n</details>\n'
}

console_section() {
  local what=$1 plural=""
  shift
  (( $# > 0 )) || return 0
  (( $# == 1 )) || plural=s
  printf '%d package%s %s:\n%s\n\n' $# "$plural" "$what" "$*"
}

error_logs() {
  local side name
  for side in "${crashed[@]}"; do
    details "evaluation of $side" <"$tmpdir/$side.log"
  done
  for name in "${eval_failed[@]}"; do
    jq -r --arg attr "$name" '.errors[] | select(.attr == $attr).error' "$eval_json" |
      details "$name"
  done
  for name in "${failed_attrs[@]}"; do
    details "$name" <"$out/logs/$name.log"
  done
}

report() {
  # shellcheck disable=SC2016
  printf '## `ci/review-pr.sh` result\n\nCommand: `%s`\nCommit: `%s`\nBase: `%s`\n' \
    "$command_line" "$head_sha" "$base_sha"
  # shellcheck disable=SC2016
  printf '\n---\n### `%s`\n' "$system"

  if (( ${#crashed[@]} > 0 )); then
    printf '❌ Evaluation failed, so nothing was built.\n'
  elif (( ${#builds[@]} + ${#eval_failed[@]} + ${#removed[@]} == 0 )); then
    printf '✅ No rebuilds.\n'
  fi
  html_section ❌ "failed to evaluate" "${eval_failed[@]}"
  html_section ❌ "failed to build" "${failed[@]}"
  html_section 🗑️ "removed" "${removed[@]}"
  html_section ✅ "built" "${built[@]}"

  local count=$(( ${#crashed[@]} + ${#eval_failed[@]} + ${#failed[@]} ))
  (( count > 0 )) || return 0
  printf '\n---\n'
  if (( count <= 2 )); then
    error_logs
  else
    printf '<details>\n<summary>Error logs: <code>%s</code></summary>\n\n' "$system"
    error_logs
    printf '</details>\n'
  fi
}

report >"$out/report.md"

printf -- "\n--------- Report for '%s' ---------\n" "$system"
(( ${#crashed[@]} == 0 )) || printf 'Evaluation failed: %s\n' "${crashed[*]}"
console_section "failed to evaluate" "${eval_failed[@]}"
console_section "failed to build" "${failed[@]}"
console_section "removed" "${removed[@]}"
console_section "built" "${built[@]}"
printf 'Report and logs: %s\n' "$out"
(( !print_result )) || cat "$out/report.md"

status=0 event=APPROVED
if (( ${#crashed[@]} + ${#eval_failed[@]} + ${#failed[@]} > 0 )); then
  status=1 event=REQUEST_CHANGES
fi
(( review )) || event=COMMENT

if (( post )); then
  printf 'Posting %s review on PR #%s...\n' "$event" "$pr" >&2
  payload="$(jq -cn --arg event "$event" --arg commit "$head_sha" --rawfile body "$out/report.md" \
    '{event: $event, commit_id: $commit, body: $body}')"
  response="$(forgejo_api POST "pulls/$pr/reviews" <<<"$payload")" ||
    die "failed to post the review on PR #$pr: $response"
fi

if (( shell && ${#paths[@]} > 0 )) && [[ -t 0 && -t 1 ]]; then
  printf 'Opening a shell with the built packages; exit it when you are done.\n' >&2
  cleanup
  unset NIX_PACKAGES_REVIEW_REEXEC
  (cd "$out" && nix shell "${paths[@]}" --command "${SHELL:-bash}") || true
fi

exit "$status"