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
  glib-networking,
  webkitgtk_4_1,
  gst_all_1,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "discratcher";
  version = "0.3.16";

  src = fetchFromGitHub {
    owner = "POPCORNBOOM";
    repo = "discratcher";
    tag = "v${finalAttrs.version}";
    hash = "sha256-RqITChYa5yZ9SQdF8RU7TGL20cisvxevAMpPC3w3TnQ=";
  };

  cargoHash = "sha256-6pAKg8WINcLZrP83mOz8OGIIvB6CrLdKotn+j/N9aJ0=";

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
    glib-networking
    webkitgtk_4_1
  ];

  preFixup =
    let
      gstPluginPath = lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0" [
        gst_all_1.gstreamer
        gst_all_1.gst-plugins-base
        gst_all_1.gst-plugins-good
        gst_all_1.gst-plugins-bad
        gst_all_1.gst-plugins-ugly
        gst_all_1.gst-libav
      ];
    in
    ''
      gappsWrapperArgs+=(
        --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "${gstPluginPath}"
      )
    '';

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
