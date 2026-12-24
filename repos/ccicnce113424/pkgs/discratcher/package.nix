{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  cargo-tauri,
  pnpm,
  fetchPnpmDeps,
  pnpmConfigHook,
  nodejs,
  pkg-config,
  wrapGAppsHook4,
  webkitgtk_4_1,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "discratcher";
  version = "0.3.14";

  src = fetchFromGitHub {
    owner = "POPCORNBOOM";
    repo = "discratcher";
    tag = "v${finalAttrs.version}";
    hash = "sha256-24L3e79ePvE6c2CDgj1lgZvGPsd73Lv8mgHT75EupUI=";
  };

  cargoHash = "sha256-FReL/cz9U154FVx6N56ZvQySVnBbxSJfju/usvFFoog=";

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-1nnCLbGVUeqicjnq3vPImKIYS5qIIviNpziDbyBe09c=";
  };

  nativeBuildInputs = [
    cargo-tauri.hook

    pnpmConfigHook
    pnpm
    nodejs

    pkg-config
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    wrapGAppsHook4
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    webkitgtk_4_1
  ];

  __structuredAttrs = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--use-github-releases" ]; };

  meta = {
    description = "Optical disc automatic calibration and pattern design tool";
    homepage = "https://github.com/POPCORNBOOM/discratcher";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ ccicnce113424 ];
    mainProgram = "discratcher";
  };
})
