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
  version = "0.3.12";

  src = fetchFromGitHub {
    owner = "POPCORNBOOM";
    repo = "discratcher";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hPQdb2F4t7oz3f+Hv88MS+ELqnYvBy5URHGZ+smQ4/E=";
  };

  cargoHash = "sha256-YAxmDJzb1601L6xqtmoMEqf94q9DhqZK+EsIjPbD3uA=";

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
