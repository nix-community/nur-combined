{
  lib,
  runCommand,
  fetchFromGitHub,
  herdr-annotate-native,
  plannotator-tui,
}:
let
  src = fetchFromGitHub {
    owner = "plannotator";
    repo = "herdr-annotate";
    rev = "fc658b97dba44a19057b00a9dd2d10a9147e6522";
    hash = "sha256-7w+K37KDUEOS2mPinOa2NdJjWlMJN7LcJCaYAjbxG84=";
  };
in
runCommand "herdr-annotate-native-plugin-0.24.0" { } ''
  mkdir -p "$out/bin" "$out/scripts"
  cp ${src}/herdr-plugin.toml "$out/herdr-plugin.toml"
  cp ${src}/scripts/plannotator-tui.sh "$out/scripts/plannotator-tui.sh"
  chmod 755 "$out/scripts/plannotator-tui.sh"
  ln -s ${herdr-annotate-native}/bin/herdr-annotate.exe "$out/bin/herdr-annotate.exe"
  ln -s ${plannotator-tui}/bin/plannotator-tui.exe "$out/bin/plannotator-tui.exe"
''
