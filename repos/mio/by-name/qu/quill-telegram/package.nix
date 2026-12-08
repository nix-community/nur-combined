{
  lib,
  stdenv,
  makeRustPlatform,
  fetchurl,
  fetchFromGitHub,
  git,
  nix,
  python3,
  writeText,
  writeShellApplication,
  apple-sdk_14,
  clang,
  cmake,
  gperf,
  openssl,
  pkg-config,
  readline,
  zlib,
  ffmpeg,
}:

let
  version = "2026.1208.7215";

  rustVersion = "1.100.1";
  rustToolchainHash = "sha256-0++GucJ1h0l0hYJNjUhRRsZ1kEHG80PoH5YiE7PqZ1I=";

  src = fetchFromGitHub {
    owner = "shinycake";
    repo = "quill";
    rev = "v${version}";
    hash = "sha256-X16NpgpXUY14K3GauROq3WVNPD8YcfunEWwtBmjJO3k=";
  };

  # Quill requires Rust 1.100, which is newer than nixpkgs-unstable's toolchain.
  rustToolchain = stdenv.mkDerivation {
    pname = "rust";
    version = rustVersion;
    src = fetchurl {
      url = "https://static.rust-lang.org/dist/rust-${rustVersion}-aarch64-apple-darwin.tar.xz";
      hash = rustToolchainHash;
    };

    nativeBuildInputs = [ clang ];
    dontConfigure = true;
    dontBuild = true;
    # Nix's default Darwin fixup strips the object members out of Rust's .rlib
    # archives, after which rustc panics while linking even a hello-world crate.
    dontStrip = true;

    unpackPhase = ''
      mkdir rust-${rustVersion}-aarch64-apple-darwin
      tar -xf "$src" --strip-components=1 \
        -C rust-${rustVersion}-aarch64-apple-darwin \
        rust-${rustVersion}-aarch64-apple-darwin/{install.sh,components,version,rustc,cargo,rust-std-aarch64-apple-darwin}
    '';
    sourceRoot = "rust-${rustVersion}-aarch64-apple-darwin";

    installPhase = ''
      runHook preInstall
      bash ./install.sh \
        --prefix="$out" \
        --disable-ldconfig \
        --components=rustc,cargo,rust-std-aarch64-apple-darwin
      runHook postInstall
    '';

    passthru = {
      badTargetPlatforms = [ ];
      targetPlatforms = [ "aarch64-darwin" ];
    };
  };

  rustPlatform = makeRustPlatform {
    rustc = rustToolchain;
    cargo = rustToolchain;
  };

  tdlibVersion = "1.8.71";
  tdlibRev = "d18edaa2992e9caf2968d44b5fb8bec52ebd1e66";
  tdlibHash = "sha256-QLEKTD7JKczOOmFh93b31Wof929lWqFG+kvPGxZMt74=";
  tdlib = stdenv.mkDerivation {
    pname = "tdlib";
    version = tdlibVersion;

    src = fetchFromGitHub {
      owner = "tdlib";
      repo = "td";
      rev = tdlibRev;
      hash = tdlibHash;
    };

    patches = [ "${src}/native/patches/tdlib-quill-takeout-contacts.patch" ];

    nativeBuildInputs = [
      cmake
      gperf
    ];

    buildInputs = [
      openssl
      readline
      zlib
    ];

    cmakeFlags = [ "-DTD_ENABLE_LTO=ON" ];
    cmakeBuildFlags = [ "tdjson" ];

    # The pkg-config paths and Darwin test source fix come from nixpkgs' tdlib
    # expression. The patch itself is Quill's reviewed export extension.
    postPatch = ''
      substituteInPlace CMake/GeneratePkgConfig.cmake \
        --replace 'function(generate_pkgconfig' \
                  'include(GNUInstallDirs)
                   function(generate_pkgconfig' \
        --replace '$'{prefix}/'$'{CMAKE_INSTALL_LIBDIR} '$'{CMAKE_INSTALL_FULL_LIBDIR} \
        --replace '$'{prefix}/'$'{CMAKE_INSTALL_INCLUDEDIR} '$'{CMAKE_INSTALL_FULL_INCLUDEDIR}
      sed -i "/vptr/d" test/CMakeLists.txt
    '';

    meta = {
      description = "TDLib ${tdlibVersion}, with Quill's export extension";
      homepage = "https://core.telegram.org/tdlib/";
      license = lib.licenses.boost;
      platforms = [ "aarch64-darwin" ];
    };
  };

  infoPlist = writeText "Quill-Info.plist" (
    lib.generators.toPlist { escape = true; } {
      CFBundleName = "Quill";
      CFBundleIdentifier = "org.shinycake.quill";
      CFBundleVersion = version;
      CFBundleShortVersionString = version;
      CFBundlePackageType = "APPL";
      CFBundleExecutable = "quill";
      CFBundleIconFile = "Quill";
      CFBundleURLTypes = [
        {
          CFBundleTypeRole = "Viewer";
          CFBundleURLName = "org.shinycake.quill";
          CFBundleURLSchemes = [ "tg" ];
        }
      ];
      NSMicrophoneUsageDescription = "Quill uses your microphone for voice and video calls.";
      NSCameraUsageDescription = "Quill uses your camera for video calls, video messages, and scanning login QR codes to link devices.";
      NSBluetoothAlwaysUsageDescription = "Quill uses Bluetooth to connect to your phone when you add or use a passkey from it with a QR code.";
      NSLocationUsageDescription = "Quill shows where you are on the map when you open Send Location in a chat.";
      NSLocationWhenInUseUsageDescription = "Quill shows where you are on the map when you open Send Location in a chat.";
      LSMinimumSystemVersion = "14.0";
      NSHighResolutionCapable = true;
    }
  );

  quillCore = rustPlatform.buildRustPackage (finalAttrs: {
    pname = "quill-telegram-unwrapped";
    inherit version src;

    cargoHash = "sha256-3xGTgmFvMrXoc2siGGaI/tePdWLTysaMt4tj6i62Acg=";

    cargoBuildType = "release";
    buildFeatures = [ "ui" ];
    cargoBuildFlags = [
      "--package"
      "quill"
      "--bin"
      "quill"
    ];

    nativeBuildInputs = [
      clang
      pkg-config
    ];

    buildInputs = [
      apple-sdk_14
      openssl
    ];

    env = {
      OPENSSL_CONF = "${openssl}/etc/ssl/openssl.cnf";
      QUILL_RELEASE_VERSION = version;
      MACOSX_DEPLOYMENT_TARGET = "14.0";
    };

    # The tests spawn a window server and the synthetic UI, which the Darwin Nix
    # sandbox does not provide. Upstream runs them in CI instead.
    doCheck = false;

    # Rust and Cargo still open the host's LibreSSL configuration during startup.
    # The Darwin sandbox refuses that read even though all build dependencies are
    # pinned; upstream's macOS build docs assume an unsandboxed developer host.
    __noChroot = true;

    postBuild = ''
      cargo build --offline --locked --release \
        --target ${stdenv.hostPlatform.rust.rustcTarget} \
        --package quill-webview \
        --bin quill-webview
    '';

    postInstall = ''
      install -Dm755 \
        target/${stdenv.hostPlatform.rust.rustcTarget}/release/quill-webview \
        "$out/bin/quill-webview"
    '';

    meta = {
      description = "Quill core release build";
      homepage = "https://github.com/shinycake/quill";
      license = lib.licenses.mit;
      platforms = [ "aarch64-darwin" ];
    };
  });
in
stdenv.mkDerivation {
  pname = "quill-telegram";
  inherit version;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  __noChroot = true;

  nativeBuildInputs = [ clang ];
  buildInputs = [ apple-sdk_14 ];

  # Upstream loads its optional tgcalls wrapper at runtime. Text, media and the
  # rest of the client work without it; building that engine is a separate task.

  installPhase = ''
    runHook preInstall

    app="$out/Applications/Quill.app"
    macos="$app/Contents/MacOS"
    resources="$app/Contents/Resources"
    frameworks="$app/Contents/Frameworks"
    mkdir -p "$macos" "$resources" "$frameworks" "$out/bin"

    cp ${quillCore}/bin/quill "$macos/quill"
    cp ${quillCore}/bin/quill-webview "$macos/quill-webview"
    cp ${src}/assets/icons/Quill.icns "$resources/Quill.icns"
    cp ${tdlib}/lib/libtdjson.dylib "$frameworks/libtdjson.dylib"

    install_name_tool -id @rpath/libtdjson.dylib "$frameworks/libtdjson.dylib"

    # The QR helper is an Objective-C program with its usage description
    # embedded in the executable, following scripts/build-qr-scanner.sh.
    qr_dir="$TMPDIR/quill-qr-scanner"
    mkdir -p "$qr_dir"
    cp ${./Info.plist} "$qr_dir/Info.plist"
    clang -fobjc-arc -mmacosx-version-min=14.0 -Wall -Wextra -Werror \
      -Wno-unused-parameter \
      -framework AppKit -framework AVFoundation -framework CoreImage \
      -framework Vision -framework CoreVideo \
      ${src}/native/qr-scanner.m \
      -Wl,-sectcreate,__TEXT,__info_plist,"$qr_dir/Info.plist" \
      -o "$macos/quill-qr-scanner"

    # Quill prefers media tools beside its executable. Bundle the two Mach-O
    # programs; codesign rejects symlinks inside an app bundle.
    install -m755 ${lib.getExe ffmpeg} "$macos/ffmpeg"
    install -m755 ${ffmpeg}/bin/ffprobe "$macos/ffprobe"

    bash ${src}/scripts/stage-licenses.sh "$resources"
    cp ${infoPlist} "$app/Contents/Info.plist"

    ln -s "$macos/quill" "$out/bin/quill"
    ln -s "$macos/quill-webview" "$out/bin/quill-webview"

    runHook postInstall
  '';

  postFixup = ''
    /usr/bin/plutil -lint "$out/Applications/Quill.app/Contents/Info.plist"
    /usr/bin/codesign --force --timestamp=none --sign - \
      "$out/Applications/Quill.app/Contents/Frameworks/libtdjson.dylib"
    /usr/bin/codesign --force --timestamp=none --sign - \
      "$out/Applications/Quill.app/Contents/MacOS/quill-qr-scanner"
    /usr/bin/codesign --force --timestamp=none --sign - \
      "$out/Applications/Quill.app/Contents/MacOS/quill-webview"
    /usr/bin/codesign --force --timestamp=none --sign - \
      "$out/Applications/Quill.app/Contents/MacOS/ffmpeg"
    /usr/bin/codesign --force --timestamp=none --sign - \
      "$out/Applications/Quill.app/Contents/MacOS/ffprobe"
    /usr/bin/codesign --force --timestamp=none --sign - \
      "$out/Applications/Quill.app/Contents/MacOS/quill"
    /usr/bin/codesign --force --timestamp=none --sign - \
      "$out/Applications/Quill.app"
  '';

  doInstallCheck = true;
  postInstallCheck = ''
    "$out/bin/quill" --version | grep -Fx 'Quill ${version}'
    "$out/bin/quill" --build-info | grep -Fx 'ui'
    "$out/bin/quill" --release-asset-name | grep -Fx 'quill-macos-aarch64'
    /usr/bin/codesign --verify --deep --strict "$out/Applications/Quill.app"
    /usr/bin/plutil -lint "$out/Applications/Quill.app/Contents/Info.plist"
  '';

  passthru = {
    inherit (quillCore) cargoDeps;
    updateScript = writeShellApplication {
      name = "update-quill-telegram";
      runtimeInputs = [
        git
        nix
        python3
      ];
      text = ''
        export UPDATE_NIX_ATTR_PATH="quill-telegram"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description = "Fast, open-source Telegram desktop client built with Rust, GPUI, and TDLib";
    homepage = "https://github.com/shinycake/quill";
    downloadPage = "https://github.com/shinycake/quill/releases/tag/v${version}";
    changelog = "https://github.com/shinycake/quill/tree/v${version}/release-notes";
    license = lib.licenses.mit;
    mainProgram = "quill";
    platforms = [ "aarch64-darwin" ];
  };
}
