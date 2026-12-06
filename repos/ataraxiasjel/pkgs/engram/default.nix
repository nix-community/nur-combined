{
  lib,
  buildGoModule,
  fetchFromGitHub,
  gitMinimal,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "engram";
  version = "3.7.2";

  src = fetchFromGitHub {
    owner = "Gentleman-Programming";
    repo = "engram";
    tag = "v${finalAttrs.version}";
    hash = "sha256-8vychLARVy7Ry+7hXx+NxnUR0KIUC5nJA+1XFduDB/M=";
  };

  vendorHash = "sha256-uNoFAUJfu3SFU9OqT1AJvHKKN6t6oPo6nC6GEbYhYJs=";

  # Tests build the CLI in isolated module-aware environments with
  # GOPROXY=off, so they need a populated module cache rather than vendor/.
  proxyVendor = true;

  preCheck = ''
    go mod download
  '';

  subPackages = [ "cmd/engram" ];

  nativeBuildInputs = [ gitMinimal ];

  env.CGO_ENABLED = "0";

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${finalAttrs.version}"
  ];

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Persistent memory system for AI coding agents";
    longDescription = ''
      Agent-agnostic Go binary providing persistent memory for AI coding
      agents, backed by SQLite with full-text search, and exposed through an
      MCP server, HTTP API, CLI and TUI.
    '';
    homepage = "https://github.com/Gentleman-Programming/engram";
    changelog = "https://github.com/Gentleman-Programming/engram/releases/tag/v${finalAttrs.version}";
    license = licenses.mit;
    maintainers = with maintainers; [ ataraxiasjel ];
    mainProgram = "engram";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };
})
