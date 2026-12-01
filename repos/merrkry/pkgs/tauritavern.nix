{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchPnpmDeps,
  cargo-tauri,
  nodejs_22,
  pnpm_11,
  pnpmConfigHook,
  pkg-config,
  wrapGAppsHook4,
  aws-lc,
  dbus,
  glib-networking,
  gst_all_1,
  gtk3,
  libayatana-appindicator,
  librsvg,
  oniguruma,
  openssl,
  webkitgtk_4_1,
  zstd,
  cacert,
  git,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  __structuredAttrs = true;

  pname = "tauritavern";
  version = "2.5.1";

  src = fetchFromGitHub {
    owner = "Darkatse";
    repo = "TauriTavern";
    tag = "v${finalAttrs.version}";
    hash = "sha256-AS3sxb2N18O74BrO9eAF08WDIv5ZtCY1EO63577s0Kk=";
  };

  cargoRoot = "src-tauri";
  buildAndTestSubdir = "src-tauri/crates/tauritavern";
  cargoHash = "sha256-Q4hIz8stz7uGlPhc/bcV8wwhO5dkuFiDRMTH6fn1GZE=";

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_11;
    fetcherVersion = 4;
    hash = "sha256-6Hl+PWy5RGqxgy/Rb/I4C7LjP4MO1Q+8TecrwV0akyM=";
  };

  strictDeps = true;
  nativeBuildInputs = [
    cargo-tauri.hook
    nodejs_22
    pnpm_11
    pnpmConfigHook
    pkg-config
    wrapGAppsHook4
  ];
  buildInputs = [
    aws-lc
    dbus
    glib-networking
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gtk3
    libayatana-appindicator
    librsvg
    oniguruma
    openssl
    webkitgtk_4_1
    zstd
  ];

  tauriBundleType = "deb";
  env.TAURITAVERN_BUILD_BRANCH = "main";

  doCheck = true;
  nativeCheckInputs = [
    cacert
    git
  ];
  checkType = "debug";
  checkNoDefaultFeatures = true;
  cargoTestFlags = [
    "--workspace"
    "--tests"
  ];
  # Upstream's `test:dom` needs Playwright browser binaries and `test:perf` needs
  # `rustup`, `valgrind`, and Chromium, none of which work in the Nix sandbox.
  preCheck = ''
    pnpm run test:contracts
  '';

  meta = {
    description = "SillyTavern rewritten in Tauri/Rust";
    homepage = "https://github.com/Darkatse/TauriTavern";
    changelog = "https://github.com/Darkatse/TauriTavern/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ merrkry ];
    mainProgram = "tauritavern";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
