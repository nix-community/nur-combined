{ pkgs, self }:
let
  scripts = ../home/users/iamanaws/config/dunst/scripts;
  settings = self.homeConfigurations."iamanaws@goliath".config.services.dunst.settings;
in
# A missing app filter would collapse unrelated notifications.
assert settings.global.data.enable_posix_regex && settings.osd.data.appname == "^osd$";
pkgs.runCommand "dunst" { nativeBuildInputs = [ pkgs.shellcheck ]; } ''
  shellcheck -s bash ${scripts}/*.sh
  dunstify() { echo "$@"; }
  wpctl() { echo "Volume: $VOLUME"; }
  export -f dunstify wpctl
  audio() { VOLUME="$1" bash -euo pipefail ${scripts}/audio.sh; }
  [[ $(audio 0.50) == *'-a osd '*"Volume: 50%" ]]
  [[ $(audio '0.50 [MUTED]') == *'Volume mute' ]]
  if audio invalid; then exit 1; fi

  # Ignore peripheral batteries and handle a full battery at the last icon index.
  export POWER_SUPPLY_ROOT="$PWD/power"
  mkdir -p power/BAT0
  echo Battery > power/BAT0/type
  echo 100 > power/BAT0/capacity
  echo Full > power/BAT0/status
  echo Device > power/BAT0/scope
  [[ -z $(bash -euo pipefail ${scripts}/battery.sh) ]]
  echo System > power/BAT0/scope
  [[ $(bash -euo pipefail ${scripts}/battery.sh) == *'100% (Full)' ]]
  touch "$out"
''
