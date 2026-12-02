{
  lib,
  stdenv,
  sources,
  source ? sources.crossdesk-server,

  xmake,
  pkg-config,
  makeWrapper,
  writableTmpDirAsHomeHook,

  asio_1_32_0,
  bashNonInteractive,
  coreutils,
  nlohmann_json,
  openssl,
  spdlog,
  sqlite,
  websocketpp,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "crossdesk-server";
  inherit (source) version src;

  postPatch = ''
    cp ${./system-deps.lua} system-deps.lua
    sed -i '1i includes("system-deps.lua")' xmake.lua
  '';

  __structuredAttrs = true;
  strictDeps = true;

  nativeBuildInputs = [
    xmake
    pkg-config
    makeWrapper
    writableTmpDirAsHomeHook
  ];

  buildInputs = [
    # patchShebangs needs a host bash for generate_certs.sh
    bashNonInteractive
    nlohmann_json
    openssl
    spdlog
    sqlite
  ]
  ++ map (name: finalAttrs.passthru.${name}) [
    "asio'"
    "websocketpp'"
  ];

  env = {
    # Read by the admin target to embed the release version
    GITHUB_REF_TYPE = "tag";
    GITHUB_REF_NAME = "v${finalAttrs.version}";
  };

  configurePhase = ''
    runHook preConfigure

    NIX_CFLAGS_COMPILE+=" $(pkg-config --cflags spdlog)"
    export NIX_CFLAGS_COMPILE

    xmake global --network=private
    xmake config --mode=release --yes --verbose

    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild

    xmake build --jobs=$NIX_BUILD_CORES --verbose crossdesk_server

    runHook postBuild
  '';

  doCheck = true;

  checkPhase = ''
    runHook preCheck

    for test in \
      admin_auth_test \
      admin_controller_test \
      credential_queue_test \
      device_retention_test \
      presence_manager_test \
      signal_negotiation_test \
      transmission_manager_test \
      turn_credentials_test; do
      xmake build --jobs=$NIX_BUILD_CORES --verbose "$test"
      xmake run "$test"
    done

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 build/linux/*/release/crossdesk_server -t $out/bin
    mkdir -p $out/share/crossdesk-server
    cp -r src/admin/web $out/share/crossdesk-server/admin
    install -Dm755 docker/generate_certs.sh $out/bin/crossdesk-server-generate-certs

    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/crossdesk_server \
      --set-default CROSSDESK_ADMIN_WEB_DIR $out/share/crossdesk-server/admin
    wrapProgram $out/bin/crossdesk-server-generate-certs \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils
          openssl
        ]
      }
  '';

  passthru = {
    # The crossdesk-asio recipe in thirdparty/asio bounds the TLS transport buffers
    "asio'" = asio_1_32_0.overrideAttrs (prevAttrs: {
      postPatch = prevAttrs.postPatch or "" + ''
        patch -p2 < ${finalAttrs.src}/thirdparty/asio/signaling-tls-buffers.patch
      '';
    });

    # The server still calls get_io_service(), which the newer Asio compatibility patch renames
    "websocketpp'" = websocketpp.overrideAttrs (prevAttrs: {
      patches = lib.filter (
        patch: !lib.hasSuffix "boost-1.87-compat.patch" (toString patch)
      ) prevAttrs.patches;
    });
  };

  meta = {
    description = "Signaling server for the CrossDesk remote desktop";
    homepage = "https://github.com/kunkundi/crossdesk-server";
    changelog = "https://github.com/kunkundi/crossdesk-server/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.lgpl3Only;
    maintainers = with lib.maintainers; [ moraxyc ];
    mainProgram = "crossdesk_server";
    platforms = lib.platforms.linux;
  };
})
