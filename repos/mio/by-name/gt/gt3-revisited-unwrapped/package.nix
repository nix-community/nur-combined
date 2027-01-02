{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  cmake,
  ninja,
  sdl3,
  zlib,
  curl,
  desktopToDarwinBundle,
  cacert,
  git,
  nix,
  nixfmt,
  python3,
  writeShellApplication,
}:

let
  version = "0.12.1";

  # cmake/Dependencies.cmake fetches Lua from lua.org at configure time; the
  # sandbox has no network, so it gets this pinned source tree instead.
  luaSrc = fetchzip {
    url = "https://www.lua.org/ftp/lua-5.5.1.tar.gz";
    hash = "sha256-vb3Nt5dMPL/G6L1MmJPGQnQT3F8p6iK6Gu2F/cG00ho=";
  };

  # cmake/RetroAchievements.cmake fetches rcheevos from GitHub; apply its
  # follow-up patch here because FetchContent_SOURCE_DIR skips PATCH_COMMAND.
  rcheevosSrc = stdenv.mkDerivation {
    pname = "rcheevos-source";
    version = "12.5.0";
    src = fetchFromGitHub {
      owner = "RetroAchievements";
      repo = "rcheevos";
      rev = "1433173220a7eaede6a9ed7a18e94117be1821e0";
      hash = "sha256-bZVhIZXi98X/uF2306OvVnlvl1wcacKc8DPRmFR19KQ=";
    };
    dontBuild = true;
    installPhase = ''
            mkdir -p "$out"
            cp -r . "$out/"
            substituteInPlace "$out/src/rcheevos/rc_internal.h" \
              --replace-fail 'RC_OFFSETOF((*(container_type*)NULL),trailing_field)' 'offsetof(container_type, trailing_field)' \
              --replace-fail '#include "rc_util.h"' "#include \"rc_util.h\"
      #include <stddef.h>"
    '';
  };

  # cmake/Dependencies.cmake fetches libchdr from git at configure time; the
  # sandbox has no network, so it gets this pinned source tree instead.
  libchdr = fetchFromGitHub {
    owner = "rtissera";
    repo = "libchdr";
    tag = "v0.3.0";
    hash = "sha256-jBk3Kd4q3HO3i2SxS0mBpQ80Vfm8vj1PQMXouK6Y/+k=";
  };

  # Likewise zstd, fetched through FetchContent since this revision.
  zstdSrc = fetchFromGitHub {
    owner = "facebook";
    repo = "zstd";
    tag = "v1.5.7";
    hash = "sha256-tNFWIT9ydfozB8dWcmTMuZLCQmQudTFJIkSr0aG7S44=";
  };

  # Dependencies.cmake fetches zlib's source for the course-data deflater even
  # when a system zlib is found. Hand it the pinned source tree.
  zlibSrc = fetchFromGitHub {
    owner = "madler";
    repo = "zlib";
    tag = "v1.3.1";
    hash = "sha256-TkPLWSN5QcPlL9D0kc/yhH0/puE9bFND24aj5NVDKYs=";
  };

  # And the shader-mod compilers.
  glslangSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "glslang";
    tag = "16.6.0";
    hash = "sha256-Dg51nelPWj19Ug1Eo2NFerDoSxEB0mo8VWsRWkNgcn8=";
  };
  spirvCrossSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Cross";
    tag = "vulkan-sdk-1.4.363.0";
    hash = "sha256-9ET3qtdCeCUC069lAtEhDCUi85qedllOncwn7Hx6zJk=";
  };
in
stdenv.mkDerivation {
  pname = "gt3-revisited";
  inherit version;

  src = fetchFromGitHub {
    owner = "matt-pulsipher";
    repo = "GT3-revisited";
    tag = "v${version}";
    hash = "sha256-dPlZUAdv13jKQzMzsqYyJSj440ENL1T1PCJTqv68Xe8=";
  };

  patches = [
    ./0001-use-desktop-to-darwin-bundle.patch
    ./0002-disable-automatic-update-dialog.patch
  ];

  nativeBuildInputs = [
    cmake
    ninja
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ desktopToDarwinBundle ];

  buildInputs = [
    sdl3
    zlib
    curl
  ];

  cmakeFlags = [
    "-DGT3R_BUILD_TESTS=OFF"
    "-DGT3R_BUILD_TOOLS=OFF"
    # desktopToDarwinBundle creates the .app from the installed desktop entry
    # and icon, avoiding upstream's sips/iconutil/codesign bundle phase.
    "-DGT3R_DARWIN_BUNDLE=OFF"
    "-DFETCHCONTENT_SOURCE_DIR_LUA=${luaSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_RCHEEVOS=${rcheevosSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_LIBCHDR=${libchdr}"
    "-DFETCHCONTENT_SOURCE_DIR_ZSTD_UPSTREAM=${zstdSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_ZLIB=${zlibSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_GLSLANG=${glslangSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_SPIRV_CROSS=${spirvCrossSrc}"
  ];

  # The game reads the disc image at run time; nothing from it is built in.
  installPhase = ''
    runHook preInstall
    cmake --install . --prefix $out
  '';

  postFixup = lib.optionalString stdenv.hostPlatform.isDarwin ''
    plist="$out/Applications/GT3 Revisited.app/Contents/Info.plist"
    cat > "$plist" <<EOF
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
      <key>CFBundleDevelopmentRegion</key>
      <string>en</string>
      <key>CFBundleExecutable</key>
      <string>GT3 Revisited</string>
      <key>CFBundleIconFile</key>
      <string>gt3r.icns</string>
      <key>CFBundleIdentifier</key>
      <string>org.gt3revisited.gt3r</string>
      <key>CFBundleInfoDictionaryVersion</key>
      <string>6.0</string>
      <key>CFBundleName</key>
      <string>GT3 Revisited</string>
      <key>CFBundleDisplayName</key>
      <string>GT3 Revisited</string>
      <key>CFBundlePackageType</key>
      <string>APPL</string>
      <key>CFBundleShortVersionString</key>
      <string>${version}</string>
      <key>CFBundleVersion</key>
      <string>${version}</string>
      <key>LSApplicationCategoryType</key>
      <string>public.app-category.racing-games</string>
      <key>LSMinimumSystemVersion</key>
      <string>12.0</string>
      <key>NSHighResolutionCapable</key>
      <true/>
      <key>GCSupportsControllerUserInteraction</key>
      <true/>
      <key>CFBundleDocumentTypes</key>
      <array>
        <dict>
          <key>CFBundleTypeName</key>
          <string>PS2 disc image</string>
          <key>CFBundleTypeRole</key>
          <string>Viewer</string>
          <key>LSHandlerRank</key>
          <string>Alternate</string>
          <key>CFBundleTypeExtensions</key>
          <array>
            <string>iso</string>
            <string>chd</string>
          </array>
        </dict>
      </array>
    </dict>
    </plist>
    EOF
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-gt3-revisited-unwrapped";
    runtimeInputs = [
      cacert
      git
      nix
      nixfmt
      python3
    ];
    text = ''
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      export UPDATE_NIX_ATTR_PATH="gt3-revisited-unwrapped"
      exec ${python3}/bin/python3 ${./update.py} "$@"
    '';
  };

  meta = {
    description = "Open reimplementation of the Gran Turismo 3 A-Spec engine (needs your own disc)";
    longDescription = ''
      GT3 Revisited reimplements the Gran Turismo 3 A-Spec engine for modern
      platforms. It contains no game data: the disc image you made from your
      own copy is read at run time (`gt3r /path/to/image.iso`).
    '';
    homepage = "https://github.com/matt-pulsipher/GT3-revisited";
    license = lib.licenses.mit;
    mainProgram = "gt3r";
    # Upstream's macOS package is Apple silicon; Windows and mobile are built
    # by its own release scripts.
    platforms = [
      "aarch64-darwin"
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
