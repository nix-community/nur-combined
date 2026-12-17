#!/usr/bin/env bash
set -euo pipefail

info_json() {
  nix-instantiate --eval --strict --json tools/update-info.nix --argstr root "$PWD" --argstr name "$1"
}

run_updater() {
  local pkg="$1" target="${2:-}" detect="${3:-}"
  local info cmd=() arg
  info=$(info_json "$pkg")
  while IFS= read -r arg; do cmd+=("$arg"); done < <(jq -r '.command[]' <<<"$info")

  if [[ "${cmd[0]}" == /nix/store/* && ! -e "${cmd[0]}" ]]; then
    # shellcheck disable=SC2016
    nix-build --no-out-link --expr '{ root, name }: let pkgs = (builtins.getFlake (toString root)).inputs.nixpkgs.legacyPackages.${builtins.currentSystem}; in pkgs.writeText "update-script" (builtins.toJSON (import ./tools/update-info.nix { inherit root name pkgs; }).command)' --argstr root "$PWD" --argstr name "$pkg" >/dev/null
  fi

  eval "$(jq -r '.env | to_entries[] | "export \(.key)=\(.value | @sh)"' <<<"$info")"

  local is_nix_update=0
  [[ "$(basename "${cmd[0]}")" == "nix-update" ]] && is_nix_update=1
  if [[ -n "$target" ]]; then
    export NUR_TARGET_VERSION="$target"
    if (( is_nix_update )); then
      local filtered=()
      for arg in "${cmd[@]}"; do [[ "$arg" == --version=* ]] || filtered+=("$arg"); done
      cmd=("${filtered[@]}" "--version=$target")
    fi
  fi
  if [[ -n "$detect" ]]; then
    if (( is_nix_update )); then cmd+=(--src-only --no-src); else export NUR_DETECT_VERSION=1; fi
  fi

  "${cmd[@]}"
}

cmd_update() {
  local pkg="$1" target="${2:-}"
  if git diff --quiet -- "pkgs/$pkg"; then
    # shellcheck disable=SC2064
    trap "git checkout -- $(printf '%q' "pkgs/$pkg") 2>/dev/null || true" ERR
  fi

  run_updater "$pkg" "$target"
  if git diff --quiet -- "pkgs/$pkg"; then
    echo "$pkg: no changes"
    return 0
  fi
  just check "$pkg"
  git diff --check
  trap - ERR
  echo "$pkg: updated and validated; nothing committed or pushed"
}

detect_one() {
  local pkg="$1" ws="$2" before after cur tgt snap cmp err
  (
    set -euo pipefail
    cd "$ws"
    git checkout -- .
    before=$(info_json "$pkg")
    if ! err=$(run_updater "$pkg" "" 1 2>&1 >/dev/null); then
      [[ "$err" == *"No version matched the regex"* ]] && exit 0
      printf '%s\n' "$err" >&2
      exit 1
    fi
    after=$(info_json "$pkg")
    cur=$(jq -r '.identity' <<<"$before")
    tgt=$(jq -r '.identity' <<<"$after")
    snap=$(jq -r '.snapshot' <<<"$before")
    [[ "$cur" == "$tgt" ]] && exit 0
    if [[ "$snap" != "true" ]]; then
      cmp=$(nix-instantiate --eval --strict --expr '{ t, c }: builtins.compareVersions t c' --argstr t "$tgt" --argstr c "$cur")
      [[ "$cmp" == "-1" ]] && exit 0
    fi
    printf '%s\t%s\t%s\n' "$cur" "$tgt" "$snap"
  )
}

cmd_check_updates() {
  local do_update=0 do_commit=0 arg
  for arg in "$@"; do
    case "$arg" in
      --update) do_update=1 ;;
      --commit) do_commit=1 ;;
      *) echo "Unknown flag: $arg" >&2; exit 2 ;;
    esac
  done
  (( do_commit && ! do_update )) && { echo "--commit requires --update" >&2; exit 2; }
  (( do_commit )) && [[ -n "$(git status --porcelain)" ]] && { echo "--commit requires a clean checkout" >&2; exit 2; }

  report() { echo "$1"; [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && echo "- $1" >> "$GITHUB_STEP_SUMMARY" || true; }

  local ws
  ws=$(mktemp -d -t nur-detect-XXXXXX)
  # shellcheck disable=SC2064
  trap "git worktree remove --force $(printf '%q' "$ws") 2>/dev/null || rm -rf $(printf '%q' "$ws")" EXIT
  git worktree add --quiet --detach "$ws" HEAD

  local pkgs=() failures=() pkg
  while IFS= read -r pkg; do pkgs+=("$pkg"); done < <(
    nix eval --impure --json --expr 'builtins.attrNames (removeAttrs (import ./. { }) ["nixosModules" "darwinModules" "homeManagerModules"])' | jq -r '.[]'
  )

  for pkg in "${pkgs[@]}"; do
    local out="" attempt ok=0 rc=0
    for attempt in 1 2 3; do
      set +e
      out=$(detect_one "$pkg" "$ws")
      rc=$?
      set -e
      if (( rc == 0 )); then ok=1; break; fi
      (( attempt < 3 )) && sleep $((attempt * 2))
    done
    if (( ! ok )); then failures+=("$pkg"); report "$pkg: failed"; continue; fi
    if [[ -z "$out" ]]; then report "$pkg: no newer version"; continue; fi

    local cur tgt snap target_arg title
    IFS=$'\t' read -r cur tgt snap <<<"$out"
    if (( do_update )); then
      target_arg="$tgt"; [[ "$snap" == "true" ]] && target_arg=""
      if cmd_update "$pkg" "$target_arg"; then
        if (( do_commit )); then
          title="$pkg: $cur -> $tgt"
          (( ${#title} >= 72 )) && title="$pkg: ${cur:0:12} -> ${tgt:0:12}"
          git add -- "pkgs/$pkg"
          git commit -m "$title"
        fi
        report "$pkg: $cur -> $tgt"
      else
        failures+=("$pkg"); report "$pkg: failed"
      fi
    else
      report "$pkg: $cur -> $tgt (read-only check)"
    fi
  done

  (( ${#failures[@]} == 0 )) || { report "Updates failed for: ${failures[*]}"; exit 1; }
}

action="${1:?action required}"; shift
case "$action" in
  update) cmd_update "$@" ;;
  check-updates) cmd_check_updates "$@" ;;
  detect) run_updater "$1" "" 1 ;;
  *) echo "Unknown action: $action" >&2; exit 2 ;;
esac
