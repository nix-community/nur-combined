{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchPnpmDeps,
  replaceVars,
  cargo-tauri,
  jq,
  moreutils,
  nodejs,
  pkg-config,
  pnpm_12,
  pnpmConfigHook,
  wrapGAppsHook3,
  glib-networking,
  libayatana-appindicator,
  libsoup_3,
  openssl,
  sqlite,
  webkitgtk_4_1,
  zstd,
  enableLinuxQuickPanelByDefault ? true,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cc-switch";
  version = "4.0.40";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "farion1231";
    repo = "cc-switch";
    tag = "v${finalAttrs.version}";
    hash = "sha256-s+w42UrPBvBL+Tcsm7twp1NR6dVy0RIJUfX8bZmgFLY=";
  };
  patches = [
    (replaceVars ./linux-quick-panel-toggle.patch {
      linuxQuickPanelDefault = lib.boolToString enableLinuxQuickPanelByDefault;
    })
  ];

  cargoRoot = "src-tauri";
  buildAndTestSubdir = finalAttrs.cargoRoot;
  cargoHash = "sha256-HzW2PEQDvZdTDWUj2uL7YH+TacOefc1vkXjKutM8pE8=";
  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs)
      pname
      version
      src
      ;
    pnpm = pnpm_12;
    fetcherVersion = 5;
    # This recipe only builds for x86_64 Linux. Skip other platforms' binaries.
    prePnpmInstall = "export pnpm_config_force_ignores_platform=false";
    hash = "sha256-05/MMdCjV6icTk36ZcFhuNj05331ygnR+Icz97AbOS8=";
  };

  nativeBuildInputs = [
    cargo-tauri.hook
    jq
    moreutils
    nodejs
    pkg-config
    pnpmConfigHook
    pnpm_12
    wrapGAppsHook3
  ];
  buildInputs = [
    glib-networking
    libayatana-appindicator
    libsoup_3
    openssl
    sqlite
    webkitgtk_4_1
    zstd
  ];

  postPatch = ''
    jq '
      del(.build.beforeBuildCommand) |
      .bundle.createUpdaterArtifacts = false |
      .plugins.updater.endpoints = []
    ' src-tauri/tauri.conf.json | sponge src-tauri/tauri.conf.json

    substituteInPlace "$cargoDepsCopy"/*/libappindicator-sys-*/src/lib.rs \
      --replace-fail 'libayatana-appindicator3.so.1' '${libayatana-appindicator}/lib/libayatana-appindicator3.so.1'
  '';
  preBuild = ''
    pnpm run build:renderer
  '';
  tauriBuildFlags = [ "--ignore-version-mismatches" ];

  # Avoid LTO memory spikes on the shared CI runner. Upstream integration
  # tests include network and interactive desktop flows.
  env = {
    CARGO_PROFILE_RELEASE_LTO = "false";
    LIBSQLITE3_SYS_USE_PKG_CONFIG = true;
    ZSTD_SYS_USE_PKG_CONFIG = true;
  };
  doCheck = false;

  meta = {
    description = "CC Switch with a configurable Linux tray Quick Panel";
    homepage = "https://github.com/farion1231/cc-switch";
    license = lib.licenses.mit;
    mainProgram = "cc-switch";
    platforms = [ "x86_64-linux" ];
  };
})
