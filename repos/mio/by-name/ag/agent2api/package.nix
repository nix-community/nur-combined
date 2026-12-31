{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  zstd,
  jemalloc,
  sqlite,
  stdenv,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "agent2api";
  version = "3.7.10";

  src = fetchFromGitHub {
    owner = "aimod-cc";
    repo = "Agent2API";
    rev = "v${finalAttrs.version}";
    hash = "sha256-KnyKn4R0NJ7a2Tg6Cu28aFo1KwRjE+OuoL94kKBVYgY=";
  };

  cargoRoot = "desktop-tauri/src-tauri";
  buildAndTestSubdir = finalAttrs.cargoRoot;
  cargoLock = {
    lockFile = "${finalAttrs.src}/desktop-tauri/src-tauri/Cargo.lock";
  };
  cargoBuildFlags = [
    "-p"
    "agent2api-server"
  ];
  buildFeatures = [ "tikv-jemallocator/unprefixed_malloc_on_supported_platforms" ];

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    zstd
    jemalloc
    sqlite
  ];
  env.JEMALLOC_OVERRIDE = "${jemalloc}/lib/libjemalloc.so";

  doCheck = false;

  installPhase = ''
    runHook preInstall

    install -Dm755 target/${stdenv.hostPlatform.config}/release/agent2api-server $out/bin/agent2api-server
    cp -r desktop-tauri/ui $out/bin/ui

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { attrPath = "agent2api"; };

  meta = {
    description = "AI routing gateway and Agent client management server";
    homepage = "https://github.com/aimod-cc/Agent2API";
    license = lib.licenses.agpl3Only;
    mainProgram = "agent2api-server";
    platforms = lib.platforms.linux;
  };
})
