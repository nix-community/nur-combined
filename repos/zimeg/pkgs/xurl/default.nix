{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule rec {
  pname = "xurl";
  version = "1.3.4";

  src = fetchFromGitHub {
    owner = "xdevplatform";
    repo = "xurl";
    rev = "refs/tags/v${version}";
    hash = "sha256-N7I+qgdsLtHd30PiEc39iY9jjJd2LuRpVH5UUF8LH1A=";
  };

  vendorHash = "sha256-3yUZZYHcDpCaK55uiVw4X9mxvda9iL+XwPpSXheKOSc=";

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-w"
    "-X github.com/xdevplatform/xurl/version.Version=${version}"
  ];

  checkFlags = [
    "-skip=^TestBuildRequest$"
  ];

  meta = with lib; {
    description = "Auth-enabled curl-like CLI for the X API";
    mainProgram = "xurl";
    homepage = "https://github.com/xdevplatform/xurl";
    changelog = "https://github.com/xdevplatform/xurl/releases/tag/v${version}";
    license = licenses.mit;
    maintainers = [ ];
  };
}
