#! /usr/bin/env nix-shell
#! nix-shell -i bash -p bash -p nix -p jq
# shellcheck shell=bash
#
# Unlike ./update.sh (which calls nix-update by hand, duplicating each
# package's flags), this runs whatever each package's own
# `passthru.updateScript` says to run. That script is normally produced by
# `nix-update-script { extraArgs = [ ... ]; }`, so package-specific flags
# (--version-regex, --version=unstable, etc.) stay defined next to the
# package instead of here.

set -uo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit

system=$(nix eval --raw --impure --expr 'builtins.currentSystem')

# nix-update evaluates `import ./.` rather than the flake, so default.nix falls
# back to `<nixpkgs>`. Point that at the flake's locked nixpkgs: otherwise
# fixed-output derivations whose contents depend on the toolchain (e.g. a
# `bun install` node_modules) get hashes the flake build cannot reproduce.
nixpkgs=$(nix eval --raw --impure --expr '(builtins.getFlake (toString ./.)).inputs.nixpkgs.outPath') || exit
export NIX_PATH="nixpkgs=$nixpkgs"

# With no arguments, update every package in the repo; otherwise update only
# the attributes named on the command line (e.g. `cdash python3Packages.foo`).
#
# Only consider git-tracked files: the flake is evaluated from a git+file://
# copy that filters out untracked paths, so untracked packages (or ones only
# `git add --intent-to-add`'d) would otherwise fail `nix eval` below.
if (($#)); then
  attrs=("$@")
else
  mapfile -t attrs < <(
    {
      git ls-files -- 'pkgs/by-name/*' | cut -d/ -f3 | sort -u
      git ls-files -- 'pkgs/python-modules/*' | sed -E 's#^pkgs/python-modules/([^/]+).*#python3Packages.\1#' | sort -u
      git ls-files -- 'pkgs/tcl-modules/*' | sed -E 's#^pkgs/tcl-modules/([^/]+).*#tcl9Packages.\1#' | sort -u
    } | sort
  )
fi

failed=()

for attr in "${attrs[@]}"; do
  err=$(mktemp)
  info=$(
    # shellcheck disable=SC2016 # this is a Nix expression, not a shell one
    nix eval --json ".#legacyPackages.${system}.${attr}" --apply '
      p:
      if (p.updateScript or null) != null then
        {
          hasScript = true;
          # Interpolating a path copies it into the store. Since Nix 2.35 the
          # flake source is not copied eagerly, so a raw path would serialise
          # to a /nix/store/...-source/... file that does not exist on disk.
          command = map (x: if builtins.isPath x then "${x}" else x) (
            if builtins.isList p.updateScript then p.updateScript else p.updateScript.command
          );
          name = p.name or "";
          pname = p.pname or "";
          version = p.version or "";
        }
      else
        { hasScript = false; }
    ' 2>"$err"
  ) || {
    echo "!! eval failed: $attr" >&2
    cat "$err" >&2
    rm -f "$err"
    failed+=("$attr")
    continue
  }
  rm -f "$err"

  [[ "$(jq -r '.hasScript' <<<"$info")" == "true" ]] || continue

  mapfile -t cmd < <(jq -r '.command[]' <<<"$info")

  # `nix eval` only reports the command's store paths, it does not build them.
  # Realise them (via a derivation that references the command string, so its
  # context pulls in every dependency) before trying to execute anything.
  # shellcheck disable=SC2016 # this is a Nix expression, not a shell one
  if ! UPDATE_NIX_ATTR_PATH="$attr" nix build --no-link --impure --expr '
    let
      flake = builtins.getFlake (toString ./.);
      system = builtins.currentSystem;
      nixpkgs = flake.inputs.nixpkgs.legacyPackages.${system};
      inherit (nixpkgs) lib;
      attr = builtins.getEnv "UPDATE_NIX_ATTR_PATH";
      drv = lib.getAttrFromPath (lib.splitString "." attr) flake.legacyPackages.${system};
      script = drv.updateScript;
      command = if builtins.isList script then script else script.command;
    in
    # `toString` would drop the context of path entries; interpolation keeps it.
    nixpkgs.writeText "update-script-deps" (lib.concatMapStringsSep " " (x: "${x}") command)
  '; then
    echo "!! failed to build update script: $attr" >&2
    failed+=("$attr")
    continue
  fi

  echo "== $attr =="
  UPDATE_NIX_NAME=$(jq -r '.name' <<<"$info") \
    UPDATE_NIX_PNAME=$(jq -r '.pname' <<<"$info") \
    UPDATE_NIX_OLD_VERSION=$(jq -r '.version' <<<"$info") \
    UPDATE_NIX_ATTR_PATH="$attr" \
    "${cmd[@]}" || failed+=("$attr")
done

if ((${#failed[@]})); then
  echo >&2
  echo "Failed: ${failed[*]}" >&2
  exit 1
fi
