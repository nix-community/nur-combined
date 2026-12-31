{
  buildGoModule,
  fetchFromGitHub,
  lib,
  nix-update-script,
  versionCheckHook,
}:
buildGoModule (finalAttrs: {
  pname = "tbxark-mcp-proxy";
  version = "1.10.0";

  src = fetchFromGitHub {
    owner = "tbxark";
    repo = "mcp-proxy";
    tag = "v${finalAttrs.version}";
    hash = "sha256-t+4Wuymxz67CyG91Ej9qriJefDoK888mwOsqGrjRr8Y=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-wBuJ6hi95D/qZTYucoyH9EC19tybmXmcITIBSisEhMQ=";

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
