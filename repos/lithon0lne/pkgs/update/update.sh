set -euo pipefail

die() {
  echo "update: $*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: update [--no-build] [PACKAGE...]

Update packages that declare passthru.updateScript, build each one and commit
the result. Without PACKAGE every updatable package is processed.
EOF
}

build=1
packages=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    --no-build)
      build=0
      ;;
    --)
      shift
      packages+=("$@")
      break
      ;;
    -*)
      die "unknown option: $1"
      ;;
    *)
      packages+=("$1")
      ;;
  esac
  shift
done

repo=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository"
cd "$repo"
[ -f flake.nix ] || die "no flake.nix in $repo"

[ -z "$(git status --porcelain)" ] || die "working tree is dirty; commit or stash changes first"

system=$(nix eval --raw --impure --expr 'builtins.currentSystem')

if [ "${#packages[@]}" -eq 0 ]; then
  names=$(nix eval --raw ".#packages.$system" --apply \
    'ps: builtins.concatStringsSep "\n" (builtins.filter (n: builtins.getAttr n ps ? updateScript) (builtins.attrNames ps))')
  mapfile -t packages <<<"$names"
fi

[ "${#packages[@]}" -gt 0 ] || die "no updatable packages found"

failed=()
updated=()
for pkg in "${packages[@]}"; do
  dir="pkgs/$pkg"
  [ -d "$dir" ] || die "unknown package: $pkg"

  old_version=$(nix eval --raw ".#packages.$system.$pkg.version")
  echo "==> $pkg $old_version"

  if ! nix-update --flake --generate-lockfile "$pkg"; then
    echo "update: nix-update failed for $pkg, reverting" >&2
    git restore --source=HEAD --staged --worktree -- "$dir"
    git clean -fdq -- "$dir"
    failed+=("$pkg")
    continue
  fi

  if [ -z "$(git status --porcelain -- "$dir")" ]; then
    echo "    already up to date"
    continue
  fi

  if [ "$build" -eq 1 ] && ! nix build --no-link ".#$pkg"; then
    echo "update: build failed for $pkg, reverting" >&2
    git restore --source=HEAD --staged --worktree -- "$dir"
    git clean -fdq -- "$dir"
    failed+=("$pkg")
    continue
  fi

  new_version=$(nix eval --raw ".#packages.$system.$pkg.version")
  if [ "$new_version" = "$old_version" ]; then
    message="$pkg: update hash"
  else
    message="$pkg: update to $new_version"
  fi

  git add -A -- "$dir"
  git commit -q -m "$message" -- "$dir"
  updated+=("$pkg $old_version -> $new_version")
  echo "    committed: $message"
done

if [ "${#updated[@]}" -gt 0 ]; then
  echo
  echo "updated ${#updated[@]} package(s):"
  printf '  %s\n' "${updated[@]}"
fi

if [ "${#failed[@]}" -gt 0 ]; then
  echo >&2
  echo "update: failed: ${failed[*]}" >&2
  exit 1
fi
