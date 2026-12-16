{
  buildGoModule,
  fetchFromGitHub,
  lib,
  nix-update-script,
  versionCheckHook,
}:
buildGoModule (finalAttrs: {
  pname = "tbxark-mcp-proxy";
  version = "1.8.0";

  src = fetchFromGitHub {
    owner = "tbxark";
    repo = "mcp-proxy";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uY4AMgiGIs1cFDK6LhyGiCApJzgbhw3gJuQe4GTWFWE=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-zenIHKflKmBnzavE0c4y33X6HC+swOUDFo/VKJn5RXw=";

  env.CGO_ENABLED = 0;

  subPackages = [ "." ];

  ldflags = [
    "-s"
    "-w"
    "-X main.BuildVersion=${finalAttrs.version}"
  ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "-version";

  passthru.updateScript = nix-update-script { };

  meta = {
    changelog = "https://github.com/tbxark/mcp-proxy/releases/tag/v${finalAttrs.version}";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "MCP proxy that exposes multiple MCP servers on separate HTTP routes";
    homepage = "https://github.com/tbxark/mcp-proxy";
    license = lib.licenses.mit;
    mainProgram = "mcp-proxy";
  };
})
