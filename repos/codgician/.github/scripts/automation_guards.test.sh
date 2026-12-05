#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

source_a="/nix/store/$(printf '%031d' 0)a-source"
source_b="/nix/store/$(printf '%031d' 0)b-source"

assert_state() {
  local old_version=$1
  local new_version=$2
  local expected=$3
  local old_source=${4-}
  local new_source=${5-}
  local actual
  actual=$(.github/scripts/classify_version.sh "$old_version" "$new_version" "$old_source" "$new_source")
  if [[ "$actual" != "$expected" ]]; then
    echo "Expected $old_version -> $new_version ($old_source -> $new_source) to be $expected, got $actual" >&2
    exit 1
  fi
}

assert_route() {
  local updater_exit=$1
  local package_changes=$2
  local version_state=$3
  local deterministic_exit=$4
  local expected=$5
  local actual
  actual=$(.github/scripts/select_update_route.sh \
    "$updater_exit" \
    "$package_changes" \
    "$version_state" \
    "$deterministic_exit")
  if [[ "$actual" != "$expected" ]]; then
    echo "Expected route $expected, got $actual" >&2
    exit 1
  fi
}

assert_state '0-unstable-2026-07-15' '0-unstable-2026-07-16' advanced
assert_state '0-unstable-2026-07-15' '0-unstable-2026-07-15' unchanged
assert_state '0-unstable-2026-07-15' '0-unstable-2026-07-14' regressed
assert_state '1.2.3' '1.2.4' advanced
# Same-day revisions of date-only unstable versions are told apart by their source.
assert_state '0-unstable-2026-07-15' '0-unstable-2026-07-15' revised "$source_a" "$source_b"
assert_state '0-unstable-2026-07-15' '0-unstable-2026-07-15' unchanged "$source_a" "$source_a"
assert_state '0-unstable-2026-07-15' '0-unstable-2026-07-15' unchanged '' "$source_b"
assert_state '0-unstable-2026-07-15' '0-unstable-2026-07-16' advanced "$source_a" "$source_b"
assert_state '1.02.3' '1.2.3' unchanged "$source_a" "$source_b"

assert_route 0 true unchanged '' up-to-date
assert_route 0 false '' '' up-to-date
assert_route 0 true advanced 0 deterministic
assert_route 0 true advanced 1 ai
assert_route 0 true revised 0 deterministic
assert_route 0 true revised 1 ai
assert_route 1 true '' '' ai
assert_route 0 true invalid '' ai

if .github/scripts/classify_version.sh \
  '0-unstable-2026-07-15' \
  '0-unstable-2026-07-15-180007' >/dev/null 2>&1; then
  echo 'Timestamped version unexpectedly passed the date-only format guard' >&2
  exit 1
fi
if .github/scripts/classify_version.sh '1.2.3' '1.2.3' /tmp/source "$source_b" >/dev/null 2>&1; then
  echo 'Non-store package source unexpectedly passed the source guard' >&2
  exit 1
fi

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir "$tmpdir/package"
printf 'safe\n' > "$tmpdir/package/update.sh"
.github/scripts/validate_package_source.sh "$tmpdir/package"
ln -s "$tmpdir/package" "$tmpdir/package-link"
if .github/scripts/validate_package_source.sh "$tmpdir/package-link" >/dev/null 2>&1; then
  echo 'Symlinked package path unexpectedly passed the package-source guard' >&2
  exit 1
fi
printf 'DENDRO_API_KEY\n' >> "$tmpdir/package/update.sh"
if .github/scripts/validate_package_source.sh "$tmpdir/package" >/dev/null 2>&1; then
  echo 'CI credential reference unexpectedly passed the package-source guard' >&2
  exit 1
fi

# Exercise the candidate version gate with real Nix evaluation and comparison.
# Formatting and the already-idempotent updater are unrelated fixture boundaries.
real_nix=$(command -v nix)
version_repo="$tmpdir/version-repo"
mkdir -p "$version_repo/.github/scripts" "$version_repo/pkgs/fixture" "$tmpdir/version-bin"
cp .github/scripts/{validate_candidate_structure,validate_package_source,classify_version,package_source}.sh "$version_repo/.github/scripts/"
cat > "$version_repo/.github/scripts/run_updater.sh" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$version_repo/.github/scripts/run_updater.sh"
cat > "$tmpdir/version-bin/nix" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1-}" == fmt ]]; then
  exit 0
fi
exec "${REAL_NIX_BIN:?}" "$@"
EOF
chmod +x "$tmpdir/version-bin/nix"
cat > "$version_repo/flake.nix" <<'EOF'
{
  outputs = { self }: {
    fixture = import ./pkgs/fixture/default.nix;
  };
}
EOF
printf '{ version = "1.2.3"; src.outPath = "%s"; repaired = false; }\n' "$source_a" > "$version_repo/pkgs/fixture/default.nix"
git -C "$version_repo" init --quiet
git -C "$version_repo" add .
git -C "$version_repo" -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit --quiet -m fixture

assert_candidate_version() {
  local version=$1
  local policy=$2
  local expected=$3
  local candidate_source=${4:-$source_a}
  local old_source=${5-}
  local actual=0
  local output_file="$tmpdir/candidate-version"
  local -a policy_args=()
  if [[ -n "$policy" || -n "$old_source" ]]; then
    policy_args=("${policy:-advanced}")
  fi
  if [[ -n "$old_source" ]]; then
    policy_args+=("$old_source")
  fi
  rm -f "$output_file"
  printf '{ version = "%s"; src.outPath = "%s"; repaired = true; }\n' "$version" "$candidate_source" > "$version_repo/pkgs/fixture/default.nix"
  (
    cd "$version_repo"
    PATH="$tmpdir/version-bin:$PATH" REAL_NIX_BIN="$real_nix" \
      bash .github/scripts/validate_candidate_structure.sh fixture 1.2.3 "$output_file" "${policy_args[@]}"
  ) > "$tmpdir/version-validation.log" 2>&1 || actual=$?
  if [[ "$actual" != "$expected" ]]; then
    cat "$tmpdir/version-validation.log" >&2
    echo "Expected candidate 1.2.3 -> $version ($candidate_source) under ${policy:-default} with baseline source '${old_source}' to exit $expected, got $actual" >&2
    exit 1
  fi
  if [[ "$actual" == 0 ]]; then
    if [[ ! -f "$output_file" || "$(cat "$output_file")" != "$version" ]]; then
      echo 'Accepted candidate did not record its actual version' >&2
      exit 1
    fi
  elif [[ -e "$output_file" ]]; then
    echo 'Rejected candidate unexpectedly recorded an accepted version' >&2
    exit 1
  fi
}

assert_candidate_version 1.2.4 '' 0
assert_candidate_version 1.2.3 '' 1
assert_candidate_version 1.2.2 '' 1
assert_candidate_version 1.2.3 unchanged 0
assert_candidate_version 1.2.4 unchanged 1
assert_candidate_version 1.2.2 unchanged 1
assert_candidate_version 1.02.3 unchanged 1
assert_candidate_version 1.2.3 unsupported 2
assert_candidate_version 1.2.3 advanced 0 "$source_b" "$source_a"
assert_candidate_version 1.2.3 advanced 1 "$source_a" "$source_a"
assert_candidate_version 1.2.4 advanced 0 "$source_b" "$source_a"
assert_candidate_version 1.2.3 unchanged 0 "$source_a" "$source_a"
assert_candidate_version 1.2.3 unchanged 1 "$source_b" "$source_a"

mkdir -p "$tmpdir/bin"
cat > "$tmpdir/bin/nix" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

case ${1-} in
  eval)
    printf '%s\n' "${MOCK_NIX_TESTS_JSON:?}"
    ;;
  build)
    printf '%s\n' "$@" > "${MOCK_NIX_BUILD_ARGS:?}"
    ;;
  *)
    echo "Unexpected mocked nix command: ${1-}" >&2
    exit 1
    ;;
esac
EOF
chmod +x "$tmpdir/bin/nix"

build_args_file="$tmpdir/build-args"
PATH="$tmpdir/bin:$PATH" \
  MOCK_NIX_TESTS_JSON='["/nix/store/first-test.drv","/nix/store/second-test.drv"]' \
  MOCK_NIX_BUILD_ARGS="$build_args_file" \
  .github/scripts/run_smoke_test.sh fixture /nix/store/fixture none
mapfile -t build_args < "$build_args_file"
if (( ${#build_args[@]} != 4 )) \
  || [[ "${build_args[0]}" != build ]] \
  || [[ "${build_args[1]}" != --no-link ]] \
  || [[ "${build_args[2]}" != /nix/store/first-test.drv ]] \
  || [[ "${build_args[3]}" != /nix/store/second-test.drv ]]; then
  echo 'Package test harness did not build every declared test' >&2
  exit 1
fi

rm -f "$build_args_file"
PATH="$tmpdir/bin:$PATH" \
  MOCK_NIX_TESTS_JSON='[]' \
  MOCK_NIX_BUILD_ARGS="$build_args_file" \
  .github/scripts/run_smoke_test.sh fixture /nix/store/fixture none
if [[ -e "$build_args_file" ]]; then
  echo 'Package test harness invoked nix build without declared tests' >&2
  exit 1
fi

models=$(PACKAGE=pi-guard-test DENDRO_API_KEY=test .github/scripts/run_pi_agent.sh --check)
if [[ "$models" != *dendro* || "$models" != *gpt-6-luna* ]]; then
  echo 'Pinned Pi environment did not load the configured Dendro model' >&2
  exit 1
fi
if ! jq -e --slurpfile catalog .github/pi/models.json '
  . as $settings |
  .defaultProvider == "dendro" and
  .defaultModel == "gpt-6-luna" and
  .defaultThinkingLevel == "xhigh" and
  ([$catalog[0].providers[$settings.defaultProvider].models[].id] | index($settings.defaultModel)) != null
' .github/pi/settings.json >/dev/null; then
  echo 'Pi startup defaults do not match the registered model and thinking level' >&2
  exit 1
fi
