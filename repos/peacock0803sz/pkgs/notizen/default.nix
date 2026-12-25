{ lib, buildGo127Module, fetchFromGitHub }:
let
  version = "1.0.0";
in
buildGo127Module {
  pname = "notizen";
  inherit version;

  src = fetchFromGitHub {
    owner = "peacock0803sz";
    repo = "notizen";
    tag = "v${version}";
    hash = "sha256-0q+aJbyvFXi8tRxnns6imY9MEk2xbse2WYh83smvPos=";
  };

  vendorHash = "sha256-n58Qmiv3gik1qkuXQFbQ+soeOQtUz1dUocEAJepqp/E=";

  ldflags = [
    "-s"
    "-w"
    "-X=main.version=v${version}"
  ];
  doCheck = false;

  meta = {
    description = "A simple note-taking CLI";
    homepage = "https://github.com/peacock0803sz/notizen";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    mainProgram = "notizen";
  };
}
