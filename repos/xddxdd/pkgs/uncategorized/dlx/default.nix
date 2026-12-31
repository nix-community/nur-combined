{
  buildGo127Module,
  fetchFromGitHub,
  lib,
  nix-update-script,
}:
buildGo127Module (finalAttrs: {
  pname = "dlx";
  version = "1.3.3";

  src = fetchFromGitHub {
    owner = "OwO-Network";
    repo = "DLX";
    tag = "v${finalAttrs.version}";
    hash = "sha256-dDYt7VRvD+AwVq7N9Sfrw1TvpeGhkovcsUfrW0klrAs=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  vendorHash = "sha256-/NSQ6bBU6Yge8PCU0Jkjm3PdXTfwOyJ1spMQf9ZKG/k=";

  meta = {
    changelog = "https://github.com/OwO-Network/DLX/releases/tag/v${finalAttrs.version}";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Self-hosted translation API server";
    homepage = "https://deeplx.owo.network";
    license = lib.licenses.mit;
    mainProgram = "DLX";
  };

  passthru.updateScript = nix-update-script { };
})
