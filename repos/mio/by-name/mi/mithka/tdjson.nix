{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  gperf,
  openssl,
  zlib,
  version,
  tdlibRev,
  tdlibHash,
  patchesRev,
  patchesHash,
}:

let
  isDarwin = stdenv.hostPlatform.isDarwin;

  # The C entry points Mithka's Dart FFI code opens. They come from the
  # session-backup and transfer-boost patches, so their presence proves the
  # series applied to the real TDLib source.
  mithkaSymbols = [
    "td_create_client_id"
    "td_mithka_export_session_string"
    "td_mithka_import_session_string"
    "td_mithka_last_error"
    "td_mithka_set_transfer_boost"
  ];

  # Applied in this order, as mithka-tdjson's patches/series lists them.
  patchNames = [
    "mithka-session-backup"
    "mithka-installed-cloud-themes"
    "mithka-transfer-boost"
    "mithka-news-feed"
  ];

  patchSource = fetchFromGitHub {
    owner = "iebb";
    repo = "mithka-tdjson";
    rev = patchesRev;
    hash = patchesHash;
  };

  availablePatches = lib.filter (name: lib.hasSuffix ".patch" name) (
    lib.attrNames (builtins.readDir (patchSource + "/patches"))
  );

  expectedPatches = lib.sort (a: b: a < b) (map (name: "${name}.patch") patchNames);

  libraryName = if isDarwin then "libtdjson.dylib" else "libtdjson.so";

  # nm on Darwin lists symbols with a leading underscore; the other platforms
  # list only the ones the library defines.
  nmFlags = if isDarwin then "-gU" else "-gD --defined-only";
  symbolPrefix = lib.optionalString isDarwin "_";

  # The target writes one library; its name differs per platform.
  # TDLib versions the Linux shared object (libtdjson.so.<version>), so
  # match any versioned variant and install it under the unversioned name.
  libraryGlob = if isDarwin then "libtdjson*.dylib" else "libtdjson.so*";
in
assert lib.assertMsg (availablePatches == expectedPatches) (
  "tdjson: the pinned Mithka patch series changed (found: "
  + lib.concatStringsSep ", " availablePatches
  + "); update patchNames in tdjson.nix"
);
stdenv.mkDerivation {
  pname = "tdjson";
  inherit version;

  src = fetchFromGitHub {
    owner = "tdlib";
    repo = "td";
    rev = tdlibRev;
    hash = tdlibHash;
  };

  patches = map (name: "${patchSource}/patches/${name}.patch") patchNames;

  nativeBuildInputs = [
    cmake
    gperf
  ];

  buildInputs = [
    openssl
    zlib
  ];

  cmakeFlags = [ "-DTD_ENABLE_LTO=OFF" ];

  # Only the JSON client library is needed, not TDLib's tests or CLI tools.
  buildPhase = ''
    runHook preBuild
    cmake --build . --target tdjson --parallel "$NIX_BUILD_CORES"
    runHook postBuild
  '';

  # Both fixes come from nixpkgs' tdlib expression.
  postPatch = ''
    substituteInPlace CMake/GeneratePkgConfig.cmake \
      --replace 'function(generate_pkgconfig' \
                'include(GNUInstallDirs)
                 function(generate_pkgconfig' \
      --replace '$'{prefix}/'$'{CMAKE_INSTALL_LIBDIR} '$'{CMAKE_INSTALL_FULL_LIBDIR} \
      --replace '$'{prefix}/'$'{CMAKE_INSTALL_INCLUDEDIR} '$'{CMAKE_INSTALL_FULL_INCLUDEDIR}
  ''
  + lib.optionalString isDarwin ''
    sed -i "/vptr/d" test/CMakeLists.txt
  '';

  installPhase = ''
    runHook preInstall

    library="$(find . -type f -name '${libraryGlob}' | head -n 1)"
    test -s "$library"

    mkdir -p "$out/lib"
    cp "$library" "$out/lib/${libraryName}"
    chmod 755 "$out/lib/${libraryName}"

    runHook postInstall
  ''
  + lib.optionalString isDarwin ''
    # The app opens the library through @rpath from its Frameworks directory.
    install_name_tool -id '@rpath/libtdjson.dylib' "$out/lib/${libraryName}"
  ''
  + ''

    symbols="$(nm ${nmFlags} "$out/lib/${libraryName}")"
    for symbol in ${lib.concatStringsSep " " mithkaSymbols}; do
      if ! grep -Eq " ${symbolPrefix}$symbol$" <<<"$symbols"; then
        echo "tdjson: the Mithka patch series did not provide $symbol" >&2
        exit 1
      fi
    done
  '';

  meta = {
    description = "TDLib JSON client library, with the Mithka patch series";
    homepage = "https://core.telegram.org/tdlib/";
    license = lib.licenses.boost;
    platforms = lib.platforms.unix;
  };
}
