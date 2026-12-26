#!@bash@/bin/bash
# SPDX-License-Identifier: MIT
set -e

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
flags_file="${config_home}/gemini-desktop-flags.conf"
flags=()
if [[ -r $flags_file ]]; then
  while IFS= read -r flag || [[ -n $flag ]]; do
    if [[ $flag =~ ^[[:space:]]*$ || $flag =~ ^[[:space:]]*# ]]; then
      continue
    fi
    flags+=("$flag")
  done < "$flags_file"
fi

extra_nix_args=(@extraArgs@)

has_user_data_dir=0
has_ozone_platform=0
has_wayland_ime=0
for arg in "${extra_nix_args[@]}" "${flags[@]}" "$@"; do
  case "$arg" in
    --user-data-dir | --user-data-dir=*)
      has_user_data_dir=1
      ;;
    --ozone-platform | --ozone-platform=* | --ozone-platform-hint | --ozone-platform-hint=*)
      has_ozone_platform=1
      ;;
    --enable-wayland-ime | --disable-wayland-ime)
      has_wayland_ime=1
      ;;
  esac
done

user_data_args=()
if [[ $has_user_data_dir -eq 0 ]]; then
  user_data_args+=("--user-data-dir=${config_home}/gemini-desktop/electron")
fi

ozone_args=()
if [[ -n "${NIXOS_OZONE_WL:-}" && "${NIXOS_OZONE_WL}" != "0" ]]; then
  if [[ $has_ozone_platform -eq 0 ]]; then
    ozone_args+=("--ozone-platform-hint=auto")
  fi
  if [[ $has_wayland_ime -eq 0 ]]; then
    ozone_args+=("--enable-wayland-ime")
  fi
fi

export PATH="${PATH:+$PATH:}@runtimePath@"
export ELECTRON_FORCE_IS_PACKAGED=true
export GEMINI_DESKTOP_EXEC="@out@/bin/gemini-desktop"
export GEMINI_SCREEN_CAPTURE_PYTHON="${GEMINI_SCREEN_CAPTURE_PYTHON:-@capturePython@/bin/python3}"
export GI_TYPELIB_PATH="@giTypelibPath@${GI_TYPELIB_PATH:+:$GI_TYPELIB_PATH}"
export GST_PLUGIN_SCANNER="${GST_PLUGIN_SCANNER:-@gstPluginScanner@}"
export GST_PLUGIN_SCANNER_1_0="${GST_PLUGIN_SCANNER_1_0:-@gstPluginScanner@}"
export GST_PLUGIN_SYSTEM_PATH_1_0="@gstPluginPath@${GST_PLUGIN_SYSTEM_PATH_1_0:+:$GST_PLUGIN_SYSTEM_PATH_1_0}"

exec "${GEMINI_ELECTRON:-@electron@/bin/electron}" "@out@/lib/gemini-desktop" \
  "${user_data_args[@]}" "${ozone_args[@]}" "${extra_nix_args[@]}" "${flags[@]}" "$@"
