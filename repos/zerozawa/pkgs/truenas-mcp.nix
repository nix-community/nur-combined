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
  version = "1.0.1";

  src = fetchFromGitHub {
    owner = "truenas";
    repo = "truenas-mcp";
    rev = "v${version}";
    hash = "sha256-GgZ8I4kRxJNrctqSg/PxAaksgdekQPL3bD4+eK2wCIU=";
  };
  vendorHash = "sha256-RCcyGLepRB1YMTb6hvAyskYTzHrKlwqjRdnRLfdydls=";

  ldflags = [
    "-s"
    "-w"
    "-X main.Version=${version}"
  ];

  meta = with lib; {
    description = "Monitor and Manage your TrueNAS via LLM using an MCP plugin.";
    homepage = "https://github.com/truenas/truenas-mcp";
    license = licenses.gpl3Only;
    mainProgram = pname;
    platforms = platforms.all;
    sourceProvenance = with sourceTypes; [ fromSource ];
  };
}
