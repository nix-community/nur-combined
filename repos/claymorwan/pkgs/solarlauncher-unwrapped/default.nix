{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchPnpmDeps,
  cargo-tauri,
  glib-networking,
  nodejs,
  pnpm,
  pnpmConfigHook,
  openssl,
  pkg-config,
  webkitgtk_4_1,
  wrapGAppsHook4,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "solarlauncher-unwrapped";
  version = "0.8.10";

  src = fetchFromGitHub {
    owner = "Team-SolarEngine";
    repo = "solar-lanucher";
    tag = finalAttrs.version;
    hash = "sha256-LAqr/DVxWPFnYzCIi8akRUrxGMF6rbtHJDacyeCweYg=";
  };

  cargoHash = "sha256-c5/5AbjftVQxKOpOor7dedKYy1oljGQtlHGsVjXYoPQ=";

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 4;
    hash = "sha256-xMMQe2WIZiXFkOUDQdZ0p48JJhz5FGTzhRHtmQMRFhU=";
  };


  nativeBuildInputs = [
    # Pull in our main hook
    cargo-tauri.hook

    # Setup pnpm
    nodejs
    pnpm
    pnpmConfigHook

    # Make sure we can find our libraries
    pkg-config
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ wrapGAppsHook4 ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    glib-networking # Most Tauri apps need networking
    openssl
    webkitgtk_4_1
  ];

  # Set our Tauri source directory
  cargoRoot = "src-tauri";
  # And make sure we build there too
  buildAndTestSubdir = finalAttrs.cargoRoot;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A multi-platform launcher for FNF";
    homepage = "https://github.com/Team-SolarEngine/solar-lanucher/";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ claymorwan ];
    mainProgram = "solarlauncher";
  };
})
