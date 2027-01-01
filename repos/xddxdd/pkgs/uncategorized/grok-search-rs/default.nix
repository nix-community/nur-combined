{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
  versionCheckHook,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "grok-search-rs";
  version = "0.1.30";
  src = fetchFromGitHub {
    owner = "Episkey-G";
    repo = "GrokSearch-rs";
    tag = "v${finalAttrs.version}";
    hash = "sha256-n5klJUkBBuY7g/xST1teYYE2E0eXle/yIY1jVpVfaUs=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-OeRxL6Aj3ikP8k9tCqB0k8uLxRWKtRAtEgheRRuCV6U=";

  postPatch = ''
    sed -i -E 's/^version = ".*"/version = "${finalAttrs.version}"/' Cargo.toml
  '';

  nativeInstallCheckInputs = [
    versionCheckHook
  ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";

  passthru.updateScript = nix-update-script { };
  meta = {
    changelog = "https://github.com/Episkey-G/GrokSearch-rs/releases/tag/v${finalAttrs.version}";
    description = "Rust MCP server for Grok web search and Tavily-backed source retrieval";
    homepage = "https://github.com/Episkey-G/GrokSearch-rs";
    license = lib.licenses.mit;
    mainProgram = "grok-search-rs";
    maintainers = with lib.maintainers; [ xddxdd ];
  };
})
