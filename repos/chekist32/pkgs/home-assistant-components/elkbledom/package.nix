{
  lib,
  buildHomeAssistantComponent,
  fetchFromGitHub,
  bleak,
  bleak-retry-connector,
}:
let
  version = "1.6.8";
in
buildHomeAssistantComponent {
  owner = "dave-code-ruiz";
  domain = "elkbledom";
  inherit version;

  src = fetchFromGitHub {
    owner = "dave-code-ruiz";
    repo = "elkbledom";
    rev = "e5dcccffb8cd45a7a5b5233b782d5c944ebdae75";
    hash = "sha256-+/vdTK9xkmGjwF3GUzujHIfH++nlVD/i1R2oswds+qY=";
  };

  dependencies = [
    bleak
    bleak-retry-connector
  ];

  meta = {
    description = "Home Assistant custom integration for ELK-BLEDOM Bluetooth LE LED strips";
    homepage = "https://github.com/dave-code-ruiz/elkbledom";
    license = lib.licenses.mit;
  };
}
