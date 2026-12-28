{
  lib,
  stdenv,
  makeRustPlatform,
  fetchFromGitHub,
  fetchurl,
  pkg-config,
  python3,
  makeBinaryWrapper,
  rust-bin,
  dbus,
  sqlite,
  xdg-utils,
  wayland,
  libxkbcommon,
  libxcb,
  fontconfig,
  freetype,
  harfbuzz,
  icu,
  lcms2,
  libjpeg,
  libpng,
  openjpeg,
  zlib,
  vulkan-loader,
}:

let
  pname = "flectar-mail";
  version = "0.1.0-beta.2";

  rustToolchain = rust-bin.stable.latest.default;
  rustPlatform = makeRustPlatform {
    cargo = rustToolchain;
    rustc = rustToolchain;
  };

  # PDFium chromium/8179, matching scripts/stage-pdfium.py in the source tree.
  pdfiumArch = {
    x86_64-linux = "linux-x64";
    aarch64-linux = "linux-arm64";
  };
  pdfiumName = pdfiumArch.${stdenv.hostPlatform.system};
  pdfium = fetchurl {
    url = "https://github.com/bblanchon/pdfium-binaries/releases/download/chromium/8179/pdfium-${pdfiumName}.tgz";
    hash =
      {
        "linux-x64" = "sha256-tHZqa/KFbvvMbDzH1q6QIr3GuzbdwazdktHxhz93P0s=";
        "linux-arm64" = "sha256-GLttVoJXso0U9sO4v7SMr3PUYVsxnKTUO0JMKgNDHZ8=";
      }
      .${pdfiumName};
  };

  # Loaded at runtime by dlopen (fontique, winit, PDFium) or linked (libdbus-1, sqlite3).
  runtimeLibs = [
    dbus
    sqlite
    wayland
    libxkbcommon
    libxcb
    fontconfig
    freetype
    harfbuzz
    icu
    lcms2
    libjpeg
    libpng
    openjpeg
    zlib
    vulkan-loader
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  inherit pname version;

  src = fetchFromGitHub {
    owner = "flectar";
    repo = "mail";
    tag = "v${finalAttrs.version}";
    hash = "sha256-8t/gYnddQjDsTD2Y9udOjzXNH6MJH+Oaz5euSX2d6C4=";
  };

  cargoLock = {
    lockFile = "${finalAttrs.src}/Cargo.lock";
    outputHashes = {
      "flectar-mail-sync-client-0.1.0" = "sha256-3hNbAlNGnNP1d1CJi1iCLujRXEKyB/Jlk8IvYZGxi5g=";
    };
  };

  nativeBuildInputs = [
    pkg-config
    python3
    makeBinaryWrapper
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux runtimeLibs;

  env = {
    LIBSQLITE3_FLAGS = "-DSQLITE_DEFAULT_PCACHE_INITSZ=0 -USQLITE_ENABLE_STAT4 -DSQLITE_DEFAULT_MEMSTATUS=0";
  };

  cargoBuildFlags = [
    "--bin"
    "flectar-mail"
  ];

  # The PDF worker loads ../lib/flectar-mail/libpdfium.so relative to the
  # executable (src/pdf_preview.rs).
  installPhase = ''
    runHook preInstall

    install -Dm755 target/${stdenv.hostPlatform.rust.cargoShortTarget}/release/flectar-mail \
      "$out/bin/.flectar-mail-unwrapped"
    install -d "$out/lib/flectar-mail"
    tar -xzf ${pdfium} -O lib/libpdfium.so > "$out/lib/flectar-mail/libpdfium.so"
    chmod 755 "$out/lib/flectar-mail/libpdfium.so"

    python3 scripts/stage-linux-metadata.py --arch ${stdenv.hostPlatform.linuxArch} _stage
    install -Dm644 _stage/usr/share/applications/com.flectar.mail.desktop \
      "$out/share/applications/com.flectar.mail.desktop"
    install -Dm644 _stage/usr/share/metainfo/com.flectar.mail.metainfo.xml \
      "$out/share/metainfo/com.flectar.mail.metainfo.xml"
    install -Dm644 resources/app-icon/flectar-mail-masked-512.png \
      "$out/share/icons/hicolor/512x512/apps/com.flectar.mail.png"
    install -Dm644 resources/app-icon/flectar-mail-masked.svg \
      "$out/share/icons/hicolor/scalable/apps/com.flectar.mail.svg"
    install -Dm644 LICENSE "$out/share/licenses/flectar-mail/LICENSE"
    cp -r LICENSES "$out/share/licenses/flectar-mail/LICENSES"
    tar -xzf ${pdfium} -C "$out/share/licenses/flectar-mail" --strip-components=1 licenses
    install -Dm644 THIRD_PARTY_NOTICES.md \
      "$out/share/doc/flectar-mail/THIRD_PARTY_NOTICES.md"
    install -Dm644 resources/fonts/google-sans-flex/OFL.txt \
      "$out/share/licenses/flectar-mail/google-sans-flex/OFL.txt"
    install -Dm644 resources/fonts/google-sans-flex/README.md \
      "$out/share/doc/flectar-mail/google-sans-flex/README.md"

    runHook postInstall
  '';

  postFixup = ''
    makeBinaryWrapper "$out/bin/.flectar-mail-unwrapped" "$out/bin/flectar-mail" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]}
    substituteInPlace "$out/share/applications/com.flectar.mail.desktop" \
      --replace-fail 'Exec=flectar-mail' "Exec=$out/bin/flectar-mail"
  '';

  # Tests need a display server and the packaged PDFium runtime.
  doCheck = false;

  # PDFium is pinned to chromium/8179 in scripts/stage-pdfium.py; no auto-update.
  passthru.autoUpdate = false;

  meta = {
    description = "A native email client built with Rust, Slint, and Blitz";
    homepage = "https://flectar.com";
    changelog = "https://github.com/flectar/mail/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.linux;
    mainProgram = "flectar-mail";
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
