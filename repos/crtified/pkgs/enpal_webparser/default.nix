{ lib
, buildHomeAssistantComponent
, fetchFromGitHub
, home-assistant
}:

let
  inherit (home-assistant.python3Packages)
    beautifulsoup4
    msgpack
    psutil
    pytest-asyncio
    pytestCheckHook;
in
buildHomeAssistantComponent rec {
  owner = "derolli1976";
  domain = "enpal_webparser";
  version = "3.3.0";

  src = fetchFromGitHub {
    inherit owner;
    repo = "enpal";
    tag = "v${version}";
    hash = "sha256-y0VG7HLcYWg+NiitwYejotSxPW8Gsof+0dFhrwjNpXM=";
  };

  dependencies = [
    beautifulsoup4
    msgpack
    psutil
  ];

  nativeCheckInputs = [
    home-assistant
    pytest-asyncio
    pytestCheckHook
  ];

  meta = {
    description = "Home Assistant integration for local monitoring of Enpal solar systems";
    homepage = "https://github.com/derolli1976/enpal";
    changelog = "https://github.com/derolli1976/enpal/releases/tag/v${version}";
    license = lib.licenses.mit;
    maintainers = [ ];
  };
}
