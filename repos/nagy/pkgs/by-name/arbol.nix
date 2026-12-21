{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "arbol";
  version = "0.1.1";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "joaommartins";
    repo = "arbol";
    tag = "v${finalAttrs.version}";
    hash = "sha256-wSZYnoVSFZQS89Zx7C+2EENTMyxLOBNNCi5oIF/WXaQ=";
  };

  cargoHash = "sha256-sa88RH5ai00UWClsasuYN2vr0q6C5JljsVbXbXOAhqA=";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Tree-sitter powered Rust workspace explorer";
    homepage = "https://github.com/joaommartins/arbol";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "arbol";
  };
})
