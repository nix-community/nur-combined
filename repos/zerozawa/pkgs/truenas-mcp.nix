{
  lib,
  fetchFromGitHub,
  buildGoModule,
}:
# v1.0.0 raised go.mod's `go` directive to 1.27.4 and its tests assert that
# toolchain (TestGoToolchainAtLeast1274); nixpkgs' default `go` now ships
# 1.27.4, so the 0.0.8-era pin on 1.27.3 no longer applies.
buildGoModule rec {
  pname = "truenas-mcp";
  version = "1.0.2";

  src = fetchFromGitHub {
    owner = "truenas";
    repo = "truenas-mcp";
    rev = "v${version}";
    hash = "sha256-nHCjgoIcY2BanTnJUZ3jPF0dZmEJw79M9ihQDLvCcVQ=";
  };
  patches = [ ./truenas-mcp-scrub-test-clock.patch ];

  vendorHash = "sha256-MT2ExeKXklD1A0OsPoH3e9we3A8OY7i9UzB0wDhCBIE=";

  ldflags = [
    "-s"
    "-w"
    "-X main.Version=${version}"
  ];

  meta = with lib; {
    description = "An MCP server for TrueNAS.";
    homepage = "https://github.com/truenas/truenas-mcp";
    license = licenses.gpl3Only;
    mainProgram = pname;
    platforms = platforms.all;
    sourceProvenance = with sourceTypes; [ fromSource ];
  };
}
