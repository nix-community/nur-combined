{
  lib,
  stdenv,
  fetchFromGitHub,
  nodejs,
  pnpm_12,
  fetchPnpmDeps,
  pnpmConfigHook,
  electron,
  ffmpeg-headless,
  systemdMinimal,
  swift,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  autoPatchelfHook,
  nix-update-script,
  nurTests,
}:

let
  # Pin the pnpm major so the offline-store layout (and therefore
  # `pnpmDeps.hash`) is stable across nixpkgs bumps of the default `pnpm`
  # attribute. Upstream requires pnpm 12.
  pnpm = pnpm_12;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "nanokvm-usb";
  version = "1.3.0";

  src = fetchFromGitHub {
    owner = "sipeed";
    repo = "NanoKVM-USB";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uNYNY78lzLjROymGYdJilAykemvPtQgjdpCtr2pmz8Q=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-vDBZbgK/Sqi6uH7ABiM+yK0AU9aNHprFheTfoIurYOU=";
  };

  nativeBuildInputs = [
    nodejs
    pnpm
    pnpmConfigHook
    makeWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
    copyDesktopItems
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    swift
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    (lib.getLib stdenv.cc.cc)
  ];

  env.ELECTRON_SKIP_BINARY_DOWNLOAD = "1";

  # Tags carry a stale version; upstream's release workflow syncs it like this.
  postPatch = ''
    node tools/update-version.mjs ${finalAttrs.version}
  '';

  # pnpmConfigHook only patches the root node_modules, and pnpm's launchers find
  # no sed in the Darwin sandbox when macOS's own sh runs them.
  preBuild = ''
    patchShebangs apps/desktop/node_modules/.bin
  ''
  # Upstream's scripts for these two need Xcode and network access.
  + lib.optionalString stdenv.hostPlatform.isDarwin ''
    pushd apps/desktop
    mkdir -p resources/native
    # Without a target, swiftc requires the macOS version of the build machine.
    swiftc -O \
      -target ${stdenv.hostPlatform.darwinArch}-apple-macosx${stdenv.hostPlatform.darwinMinVersion} \
      -o resources/nanokvm-capture native/nanokvm-capture.swift
    $CXX -std=c++20 -O2 -bundle -undefined dynamic_lookup \
      -DNAPI_DISABLE_CPP_EXCEPTIONS \
      -I${electron.headers}/include/node \
      -I$(echo ../../node_modules/.pnpm/node-addon-api@*/node_modules/node-addon-api) \
      -framework ApplicationServices -framework CoreFoundation -framework CoreGraphics \
      -o resources/native/mouse_hook.node native/macos/src/mouse_hook.cpp
    popd
  '';

  buildPhase = ''
    runHook preBuild

    cp -r ${electron.dist} electron-dist
    chmod -R u+w electron-dist

    pushd apps/desktop
    pnpm run build
    pnpm exec electron-builder \
      --dir \
      --publish never \
      -c.electronDist=../../electron-dist \
      -c.electronVersion=${electron.version} \
      -c.mac.identity=null \
      -c.mac.forceCodeSigning=false
    popd

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

  ''
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    mkdir -p $out/share/nanokvm-usb
    cp -r apps/desktop/dist/linux*-unpacked/resources/app.asar* $out/share/nanokvm-usb/

    install -Dm644 apps/desktop/build/icons/512x512.png \
      $out/share/icons/hicolor/512x512/apps/nanokvm-usb.png

    # Uncompressed capture runs ffmpeg, and listing serial ports runs udevadm.
    makeWrapper ${lib.getExe electron} $out/bin/nanokvm-usb \
      --add-flags $out/share/nanokvm-usb/app.asar \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations}}" \
      --set-default ELECTRON_FORCE_IS_PACKAGED 1 \
      --set-default FFMPEG_PATH ${lib.getExe ffmpeg-headless} \
      --suffix PATH : ${lib.makeBinPath [ systemdMinimal ]} \
      --inherit-argv0
  ''
  + lib.optionalString stdenv.hostPlatform.isDarwin ''
    mkdir -p $out/Applications
    cp -r apps/desktop/dist/mac*/NanoKVM-USB.app $out/Applications/

    # Copy app-update.yml for electron-updater
    cp apps/desktop/dev-app-update.yml \
      $out/Applications/NanoKVM-USB.app/Contents/Resources/app-update.yml

    makeWrapper $out/Applications/NanoKVM-USB.app/Contents/MacOS/NanoKVM-USB $out/bin/nanokvm-usb
  ''
  + ''

    runHook postInstall
  '';

  # The app only logs a missing or unloadable native module, so check them here.
  doInstallCheck = stdenv.hostPlatform.isDarwin;
  installCheckPhase = ''
    runHook preInstallCheck

    resources=$out/Applications/NanoKVM-USB.app/Contents/Resources/app.asar.unpacked/resources
    ELECTRON_RUN_AS_NODE=1 $out/bin/nanokvm-usb \
      -e 'require("assert").equal(typeof require(process.argv[1]).startHook, "function")' \
      $resources/native/mouse_hook.node
    # Without arguments the helper prints its usage and exits with 2.
    ($resources/nanokvm-capture 2>&1 || true) | grep "usage: nanokvm-capture"

    runHook postInstallCheck
  '';

  # serialport ships prebuilt addons for musl and Android next to the glibc one.
  autoPatchelfIgnoreMissingDeps = [
    "libc.musl-*"
    "libc++_shared.so"
    "liblog.so"
  ];

  desktopItems = [
    (makeDesktopItem {
      name = finalAttrs.pname;
      exec = finalAttrs.pname;
      icon = finalAttrs.pname;
      desktopName = "NanoKVM-USB";
      comment = finalAttrs.meta.description;
      categories = [
        "System"
        "RemoteAccess"
      ];
      keywords = [
        "KVM"
        "Remote"
        "USB"
        "NanoKVM"
      ];
    })
  ];

  passthru = {
    # Upstream tag `1.1.0` is missing the `v` prefix used by every other release,
    # which trips nix-update's version sorting (alpha < numeric) and causes it to
    # pick `1.1.0` as the latest. Restrict to tags shaped like `vX.Y.Z` so the
    # comparison stays sane.
    updateScript = nix-update-script {
      extraArgs = [
        "--version-regex"
        "v(.*)"
      ];
    };
    tests = lib.optionalAttrs (nurTests ? nanokvm-usb) {
      inherit (nurTests) nanokvm-usb;
    };
  };

  meta = {
    description = "NanoKVM-USB Desktop (Electron + React client)";
    homepage = "https://github.com/sipeed/NanoKVM-USB";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = finalAttrs.pname;
    maintainers = [ lib.maintainers.codgician ];
  };
})
