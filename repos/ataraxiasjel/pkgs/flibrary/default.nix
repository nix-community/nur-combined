{
  lib,
  stdenv,
  fetchgit,
  cmake,
  ninja,
  pkg-config,
  gitMinimal,
  qt6,
  boost,
  gtest,
  plog,
  xercesc,
  libjxl,
  cimg,
  sqlite,
  djvulibre,
  poppler,
  zlib,
  icu,
  libxml2,
  makeWrapper,
  buildNpmPackage,
  writeShellScriptBin,
  writeShellApplication,
  nix-update,
  coreutils,
}:

let
  mkReactApp =
    version: src:
    buildNpmPackage {
      pname = "flibrary-reactapp";
      inherit version;
      # Keep src as a direct binding; nix-update locates the subpackage's
      # npmDepsHash through this attribute position.
      src = src;
      sourceRoot = "${src.name}/src/ext/ReactApp";
      npmDepsHash = "sha256-CEvPgmZuI6DReiFs4ydcMilV356ci3W/Kjv9IeGoIU0=";
      installPhase = ''
        runHook preInstall
        mkdir -p $out
        cp -r dist/. $out/
        runHook postInstall
      '';
    };

  hashScript = writeShellScriptBin "flibrary-opds-hash" ''
    set -eu
    export PATH="${lib.makeBinPath [ coreutils ]}:$PATH"
    if [ "$#" -ne 2 ]; then
      echo "usage: flibrary-opds-hash USER PASSWORD" >&2
      exit 2
    fi
    machine_id=""
    for f in /var/lib/dbus/machine-id /usr/local/var/lib/dbus/machine-id; do
      if [ -r "$f" ]; then
        machine_id=$(head -c 32 "$f" | tr -d '\n')
        break
      fi
    done
    printf '%s%s:%s' "$machine_id" "$1" "$2" | md5sum | cut -d' ' -f1
  '';
in
stdenv.mkDerivation (finalAttrs: {
  pname = "flibrary-headless";
  version = "2.7.4";

  src = fetchgit {
    url = "https://github.com/heimdallr/books";
    tag = "Release/2/${finalAttrs.version}";
    fetchSubmodules = true;
    hash = "sha256-yK0MIoio0BLcKm7KR5KwqxAyEY7bT43Zf7fm38FlvWA=";
  };

  patches = [ ./nix-build.patch ];
  patchFlags = [
    "-p1"
    "--fuzz=0"
  ];

  postPatch = ''
    grep -q 'REACTAPP_PREBUILT_DIR' CMakeLists.txt
    grep -q 'pkg_check_modules(POPPLER_CPP' CMakeLists.txt
    if grep -q 'conan_install' CMakeLists.txt; then
      echo "CMakeLists.txt no longer matches the Nix build assumptions" >&2
      exit 1
    fi
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    gitMinimal
    qt6.qttools
    makeWrapper
  ];

  dontWrapQtApps = true;
  strictDeps = true;

  buildInputs = [
    qt6.qtbase
    qt6.qtsvg
    qt6.qtwebsockets
    qt6.qthttpserver
    qt6.qtwayland
    qt6.qtimageformats
    plog.dev
    (lib.getLib boost)
    (lib.getDev boost)
    (lib.getLib gtest)
    (lib.getDev gtest)
    xercesc
    (lib.getLib libjxl)
    (lib.getDev libjxl)
    cimg
    (lib.getLib sqlite)
    sqlite.dev
    (lib.getLib djvulibre)
    djvulibre.dev
    (lib.getLib poppler)
    poppler.dev
    (lib.getLib zlib)
    zlib.dev
    (lib.getLib icu)
    icu.dev
    (lib.getLib libxml2)
    libxml2.dev
  ];

  cmakeFlags = [
    "-GNinja"
    "-DCMAKE_BUILD_TYPE=Release"
    "-DCMAKE_CXX_STANDARD=23"
    "-DQT_BIN_DIR=${lib.getBin qt6.qttools}/bin"
    "-DCIMG_INCLUDE_DIR=${cimg}/include"
    "-DREACTAPP_PREBUILT_DIR=${finalAttrs.passthru.reactApp}"
  ];

  buildPhase = ''
    runHook preBuild
    ninja -j$NIX_BUILD_CORES opds locales
    runHook postBuild
  '';

  doInstallCheck = true;

  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/opds --version
    test -f $out/libexec/flibrary/ReactApp/index.html
    test -f $out/libexec/flibrary/locales/FLibrary_en.qm
    test -f $out/libexec/flibrary/lib/7z.so
    test -n "$($out/bin/flibrary-opds-hash test test)"
    runHook postInstallCheck
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/libexec/flibrary/lib
    cp bin/opds bin/genres.json bin/LICENSE.txt $out/libexec/flibrary/
    cp -r bin/ReactApp bin/locales $out/libexec/flibrary/
    cp -a lib/. $out/libexec/flibrary/lib/

    makeWrapper $out/libexec/flibrary/opds $out/bin/opds \
      --prefix LD_LIBRARY_PATH : "$out/libexec/flibrary/lib:${lib.makeLibraryPath [ djvulibre ]}" \
      --prefix QT_PLUGIN_PATH : "${
        lib.makeSearchPath "lib/qt-6/plugins" [
          qt6.qtbase
          qt6.qtimageformats
          qt6.qtsvg
        ]
      }"
    install -m755 ${hashScript}/bin/flibrary-opds-hash $out/bin/flibrary-opds-hash

    runHook postInstall
  '';

  passthru = {
    reactApp = mkReactApp finalAttrs.version finalAttrs.src;
    updateScript = "${
      writeShellApplication {
        name = "update-flibrary";
        runtimeInputs = [ nix-update ];
        text = ''
          nix-update --version-regex 'Release/2/(.*)' "$@"
          nix-update --version=skip --no-src --subpackage reactApp "$@"
        '';
      }
    }/bin/update-flibrary";
  };

  meta = {
    description = "FLibrary OPDS/web server (headless build from source)";
    homepage = "https://github.com/heimdallr/books";
    changelog = "https://github.com/heimdallr/books/releases";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ ataraxiasjel ];
    mainProgram = "opds";
    # Upstream's Linux release/7-Zip path is x86_64-only; aarch64 is untested.
    platforms = [ "x86_64-linux" ];
  };
})
