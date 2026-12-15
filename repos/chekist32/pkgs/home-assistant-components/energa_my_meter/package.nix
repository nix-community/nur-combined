{
  lib,
  buildHomeAssistantComponent,
  fetchFromGitHub,
  lxml,
  mechanize,
}:
let
  version = "2.4.6";
in
buildHomeAssistantComponent {
  owner = "thedeemling";
  domain = "energa_my_meter";
  inherit version;

  src = fetchFromGitHub {
    owner = "thedeemling";
    repo = "hass-energa-my-meter";
    tag = "v${version}";
    hash = "sha256-5Xqvnydmz/3pxBnpyp8YzlP+eBOx6BMG0HA1/bG9EQw=";
  };

  dependencies = [
    lxml
    mechanize
  ];

  meta = {
    description = "Home Assistant custom integration for Energa-Operator Mój Licznik";
    homepage = "https://github.com/thedeemling/hass-energa-my-meter";
    license = lib.licenses.mit;
  };
}
