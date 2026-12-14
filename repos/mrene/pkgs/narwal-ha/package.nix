{
  lib,
  fetchFromGitHub,
  buildHomeAssistantComponent,
  home-assistant,
}:

let
  pname = "narwal-ha";
  version = "1.0.12";
  owner = "sjmotew";
  domain = "narwal";

  src = fetchFromGitHub {
    inherit owner;
    repo = "NarwalIntegration";
    tag = "v${version}";
    hash = "sha256-EVqtP17zRZt706i5Zvz1FB/xBgo0LtmTI/oURUW+yMM=";
  };

  bbpb = home-assistant.python3Packages.callPackage ./bbpb.nix { };
in

buildHomeAssistantComponent {
  inherit
    pname
    version
    owner
    domain
    src
    ;

  dontBuild = true;

  dependencies = with home-assistant.python3Packages; [
    bbpb
    pillow
    websockets
  ];

  passthru = { inherit bbpb; };

  meta = with lib; {
    description = "Narwal Flow robot vacuum integration for Home Assistant";
    homepage = "https://github.com/sjmotew/NarwalIntegration";
    license = licenses.mit;
    maintainers = with maintainers; [ mrene ];
    platforms = platforms.all;
  };
}
