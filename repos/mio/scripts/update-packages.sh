#!/usr/bin/env bash

set -euo pipefail

system="${SYSTEM:-$(nix eval --raw --impure --expr 'builtins.currentSystem')}"
export SYSTEM="$system"

# Resolve the supported packages and updater values in one evaluation. The
# standard `packages` flake output is special-cased by Nix, so use the complete
# package scope under `legacyPackages`.
package_json="$(
  nix eval --impure --json \
    --apply '
      packages:
      let
        system = builtins.getEnv "SYSTEM";
        names = builtins.filter
          (name:
            let
              package = packages.${name};
              updater = package.passthru.updateScript or null;
            in
            builtins.isAttrs package
            && (package.type or null) == "derivation"
            && builtins.elem system (package.meta.platforms or [])
            && package.meta.mainProgram or null != null
            && builtins.match ".*source/by-name/.*" (toString (package.meta.position or "")) != null
            && builtins.match ".*source/pkgs/by-name/.*" (toString (package.meta.position or "")) == null
            && builtins.isAttrs (package.passthru or {})
            && (package.passthru ? updateScript)
            && updater != null
            && (
              (builtins.isAttrs updater && (updater.type or null) == "derivation")
              || !builtins.isAttrs updater
            )
          )
          (builtins.attrNames packages);
        describe = package:
          let script = package.passthru.updateScript;
          in
          if (script.type or null) == "derivation" then { kind = "derivation"; }
          else if builtins.isAttrs script && script ? program then { kind = "app"; value = script.program; }
          else if builtins.isAttrs script && script ? command then {
            kind = "command";
            value = map toString (builtins.filter (arg: arg != null) script.command);
          }
          else if builtins.isList script then { kind = "command"; value = map toString script; }
          else if builtins.isPath script then { kind = "path"; value = toString script; }
          else if builtins.isString script then { kind = "path"; value = script; }
          else { kind = "unsupported"; value = builtins.typeOf script; };
      in
      map (name: { inherit name; update = describe packages.${name}; }) names
    ' ".#legacyPackages.${system}"
)" || {
  echo "Unable to discover package update scripts." >&2
  exit 1
}
mapfile -t packages < <(jq -r '.[].name' <<<"$package_json")

# Update scripts that need macOS tooling (Xcode) are run by the darwin job of
# the update workflow; skip them here when SKIP_PACKAGES lists them.
read -r -a skip_packages <<<"${SKIP_PACKAGES:-}"
if (( ${#skip_packages[@]} > 0 )); then
  filtered=()
  for package in "${packages[@]}"; do
    skip=0
    for skipped in "${skip_packages[@]}"; do
      if [[ "$package" == "$skipped" ]]; then
        skip=1
      fi
    done
    if (( skip == 0 )); then
      filtered+=("$package")
    fi
  done
  packages=("${filtered[@]}")
fi
read -r -a only_packages <<<"${ONLY_PACKAGES:-}"
if (( ${#only_packages[@]} > 0 )); then
  filtered=()
  for package in "${packages[@]}"; do
    for selected in "${only_packages[@]}"; do
      if [[ "$package" == "$selected" ]]; then
        filtered+=("$package")
        break
      fi
    done
  done
  packages=("${filtered[@]}")
fi

if (( ${#packages[@]} == 0 )); then
  echo "No executable package update scripts found for ${system}." >&2
  exit 0
fi

# Validate every updater before the batch runs, so a malformed updateScript
# cannot leave a partially updated tree.
preflight_failed=()
for package in "${packages[@]}"; do
  update_json=$(jq -c --arg name "$package" '.[] | select(.name == $name) | .update' <<<"$package_json")
  kind=$(jq -r '.kind' <<<"$update_json")
  case "$kind" in
    derivation)
      ;;
    app)
      program=$(jq -r '.value' <<<"$update_json")
      if [[ ! -x "$program" ]]; then
        echo "Updater app program is missing or not executable for ${package}: ${program}" >&2
        preflight_failed+=("$package")
      fi
      ;;
    command)
      command_path=$(jq -r '.value[0] // empty' <<<"$update_json")
      if [[ -z "$command_path" ]] || ! command -v "$command_path" >/dev/null 2>&1; then
        echo "Updater executable is missing for ${package}: ${command_path}" >&2
        preflight_failed+=("$package")
      fi
      ;;
    path)
      script_path=$(jq -r '.value' <<<"$update_json")
      source_relative="${script_path#*-source/}"
      if [[ "$source_relative" != "$script_path" && -x "$PWD/$source_relative" ]]; then
        script_path="$PWD/$source_relative"
        echo "Using checkout updater script: $script_path"
      fi
      if [[ ! -x "$script_path" ]]; then
        echo "Updater script is missing or not executable for ${package}: ${script_path}" >&2
        preflight_failed+=("$package")
      fi
      ;;
    *)
      echo "Unsupported updateScript for ${package}: $(jq -r '.value' <<<"$update_json")" >&2
      preflight_failed+=("$package")
      ;;
  esac
done
if (( ${#preflight_failed[@]} > 0 )); then
  printf 'Updater preflight failures: %s\n' "${preflight_failed[*]}" >&2
  exit 1
fi
if [[ "${PREFLIGHT_ONLY:-0}" == 1 ]]; then
  echo "All package update scripts passed preflight for ${system}."
  exit 0
fi

failed=()
for package in "${packages[@]}"; do
  echo "::group::Updating ${package}"
  update_json=$(jq -c --arg name "$package" '.[] | select(.name == $name) | .update' <<<"$package_json")
  kind=$(jq -r '.kind' <<<"$update_json")
  case "$kind" in
    derivation)
      if out=$(nix build --impure ".#legacyPackages.${system}.${package}.passthru.updateScript" --no-link --print-out-paths); then
        mapfile -t executables < <(find "$out/bin" -maxdepth 1 -type f -perm -u+x -print 2>/dev/null)
        if (( ${#executables[@]} == 1 )) && env UPDATE_NIX_ATTR_PATH="$package" "${executables[0]}"; then
          echo "Updated ${package}."
        else
          echo "Could not identify and run the updater executable for ${package}." >&2
          failed+=("$package")
        fi
      else
        echo "Could not build updater for ${package}." >&2
        failed+=("$package")
      fi
      ;;
    app)
      program=$(jq -r '.value' <<<"$update_json")
      if env UPDATE_NIX_ATTR_PATH="$package" "$program"; then
        echo "Updated ${package}."
      else
        echo "Update failed for ${package}." >&2
        failed+=("$package")
      fi
      ;;
    command)
      mapfile -t cmd_args < <(jq -r '.value[]' <<<"$update_json")
      if env UPDATE_NIX_ATTR_PATH="$package" "${cmd_args[@]}"; then
        echo "Updated ${package}."
      else
        echo "Update failed for ${package}." >&2
        failed+=("$package")
      fi
      ;;
    path)
      script_path=$(jq -r '.value' <<<"$update_json")
      source_relative="${script_path#*-source/}"
      if [[ "$source_relative" != "$script_path" && -x "$PWD/$source_relative" ]]; then
        script_path="$PWD/$source_relative"
        echo "Using checkout updater script: $script_path"
      fi
      if env UPDATE_NIX_ATTR_PATH="$package" "$script_path"; then
        echo "Updated ${package}."
      else
        echo "Update failed for ${package}." >&2
        failed+=("$package")
      fi
      ;;
  esac
  echo "::endgroup::"
done

if (( ${#failed[@]} > 0 )); then
  printf 'Package update failures: %s\n' "${failed[*]}" >&2
  exit 1
fi
