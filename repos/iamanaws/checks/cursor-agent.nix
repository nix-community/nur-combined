{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # Render the actual activation block against a disposable home.
  module = import ../home/users/iamanaws/config/cursor-agent.nix {
    inherit inputs pkgs;
    lib = lib // {
      inherit (inputs.home-manager.lib) hm;
    };
    hostConfig.isGraphical = true;
    config = {
      home.homeDirectory = "test home";
      xdg.enable = true;
      xdg.configHome = "test home/config";
    };
  };
  activation = pkgs.writeText "activate-cursor.sh" module.home.activation.cursorAgentConfig.data;
  directory = if pkgs.stdenv.hostPlatform.isLinux then "config/cursor" else ".cursor";
in
pkgs.runCommand "home-cursor-agent" { nativeBuildInputs = [ pkgs.jaq ]; } ''
  set -eu
  umask 022
  file="test home/${directory}/cli-config.json"
  warnEcho() { echo "$@" >&2; }
  errorEcho() { echo "$@" >&2; }
  activate() { source ${activation}; }

  DRY_RUN=1 activate
  [[ ! -e "test home" ]]
  activate
  [[ $(stat -c %a "$file") == 600 ]]
  jaq -e '.version == 1 and .editor.vimMode == false and .permissions.allow == []' "$file"

  echo '{"login":"keep","attribution":{"custom":42,"attributeCommitsToAgent":true}}' > "$file"
  chmod 644 "$file"
  activate
  [[ $(stat -c %a "$file") == 600 ]]
  jaq -e '.login == "keep" and .attribution == {
    "custom":42, "attributeCommitsToAgent":false, "attributePRsToAgent":false
  }' "$file"
  inode=$(stat -c %i "$file")
  activate
  [[ $(stat -c %i "$file") == "$inode" ]]

  for invalid in "" '{' '[]' 'null' '"string"' '{} {}' '{} {'; do
    printf '%s' "$invalid" > "$file"
    activate 2>warnings
    grep -q 'Skipping' warnings
    printf '%s' "$invalid" | cmp - "$file"
  done
  touch "$out"
''
