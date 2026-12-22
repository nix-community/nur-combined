{
  lib,
  aws-lc,
  fetchFromGitHub,
  pkg-config,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "comfyui-workflow-mcp";
  version = "0.4.1";

  src = fetchFromGitHub {
    owner = "Silicon-AI-Garden-Ecosystem";
    repo = "comfyui-workflow-mcp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uez2UtDo2RmPKzfepbfX9QhOLC1rTNhV5x4IuushgPY=";
  };

  cargoHash = "sha256-lTefePZBVmXytPf1E7mKhte847RCyHa4SF4tTFSlloc=";

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    aws-lc
  ];

  doCheck = true;

  meta = {
    description = "A ComfyUI workflow MCP friendly to both humans and agents";
    homepage = "https://github.com/Silicon-AI-Garden-Ecosystem/comfyui-workflow-mcp";
    changelog = "https://github.com/Silicon-AI-Garden-Ecosystem/comfyui-workflow-mcp/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ knightfemale ];
    mainProgram = "comfyui-workflow-mcp";
    platforms = [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-linux"
    ];
  };
})
