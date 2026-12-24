{
  lib,
  aws-lc,
  fetchFromGitHub,
  pkg-config,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "comfyui-workflow-mcp";
  version = "0.5.0";

  src = fetchFromGitHub {
    owner = "Silicon-AI-Garden-Ecosystem";
    repo = "comfyui-workflow-mcp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-k89XpvlLBizfz76hOs41X8UK9TFeurdXEjd3KlB3x4Q=";
  };

  cargoHash = "sha256-msvX3LMdkGQ+HMPRs3lKUR3f2TjgoSORZVXmPRO2kWk=";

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
