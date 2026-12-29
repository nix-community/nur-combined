{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  makeBinaryWrapper,
  patchelf,
  desktop-file-utils,
  pkg-config,
  clang,
  cmake,
  python3,
  xdg-utils,
  zenity,
  alsa-lib,
  speechd,
  vulkan-loader,
  wayland,
  libxkbcommon,
  libxcb,
  freetype,
  fontconfig,
  harfbuzz,
  jbig2dec,
  libjpeg,
  libpng,
  openjpeg,
  zlib,
  gumbo,
  mujs,
  lcms2,
  openssl,
  sqlite,
  nix-update-script,
}:
let
  # patch_gpui.py expects gpui-0.2.2 in CARGO_HOME/registry/src and fetches
  # xim-ctext and mupdf-sys; supply all three offline.
  patchedCrates = {
    gpui = fetchurl {
      url = "https://static.crates.io/crates/gpui/gpui-0.2.2.crate";
      hash = "sha256-l5tFz6bscjtvQjMJFaGzdpuTDQKy1QX5aX+MpgK+5wc=";
    };
    xim-ctext = fetchurl {
      url = "https://static.crates.io/crates/xim-ctext/xim-ctext-0.3.0.crate";
      hash = "sha256-KsYacGLEDzw3tugu7u+DXVzHgktjKnJ4SomzljwzKEw=";
    };
    mupdf-sys = fetchurl {
      url = "https://static.crates.io/crates/mupdf-sys/mupdf-sys-0.8.0.crate";
      hash = "sha256-HCB1XpaU5D2kzo7i4CEdY4g8zNaNMU6k1RjAMe/ufY4=";
    };
  };

  runtimeLibs = [
    libxcb
    libxkbcommon
    alsa-lib
    speechd
    vulkan-loader
    wayland
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "kitab";
  version = "1.71.0";

  src = fetchFromGitHub {
    owner = "t21dev";
    repo = "kitab";
    tag = "v${finalAttrs.version}";
    hash = "sha256-YGIiIVHeFHO1UiP/HCDEv7nn4ZqZM4ZYeVV9utSyGqM=";
  };

  cargoHash = "sha256-ibk3kRD2j0iAnyGToWmb4IzCBt/pSbr9xSuVuLOr4oA=";

  prePatch = ''
    mkdir -p cargo-home/registry/src/crates-io
    tar -xzf ${patchedCrates.gpui} -C cargo-home/registry/src/crates-io
    export CARGO_HOME="$PWD/cargo-home"
    substituteInPlace tools/patch_gpui.py \
      --replace-fail \
        'https://static.crates.io/crates/xim-ctext/xim-ctext-0.3.0.crate' \
        'file://${patchedCrates.xim-ctext}' \
      --replace-fail \
        'https://static.crates.io/crates/mupdf-sys/mupdf-sys-0.8.0.crate' \
        'file://${patchedCrates.mupdf-sys}'
    python3 tools/patch_gpui.py
  '';

  nativeBuildInputs = [
    desktop-file-utils
    makeBinaryWrapper
    patchelf
    rustPlatform.bindgenHook
    clang
    cmake
    pkg-config
    python3
  ];

  buildInputs = [
    freetype
    fontconfig
    harfbuzz
    jbig2dec
    libjpeg
    libpng
    openjpeg
    zlib
    gumbo
    mujs
    lcms2
    openssl
    sqlite
    libxcb
    libxkbcommon
  ];

  cargoBuildFlags = [
    "-p"
    "kitab"
  ];

  # Tests use the fixture corpus in tests/fixtures/expected.json; -p kitab
  # builds only the GUI binary and skips them.
  doCheck = false;

  installPhase = ''
    runHook preInstall

    install -Dm755 target/${stdenv.hostPlatform.rust.cargoShortTarget}/release/kitab \
      "$out/bin/.kitab-unwrapped"

    install -Dm644 packaging/linux/dev.t21.kitab.desktop \
      "$out/share/applications/dev.t21.kitab.desktop"
    install -Dm644 packaging/linux/dev.t21.kitab.xml \
      "$out/share/mime/packages/dev.t21.kitab.xml"
    install -Dm644 packaging/linux/dev.t21.kitab.thumbnailer \
      "$out/share/thumbnailers/dev.t21.kitab.thumbnailer"
    install -Dm644 packaging/linux/dev.t21.kitab.metainfo.xml \
      "$out/share/metainfo/dev.t21.kitab.metainfo.xml"
    cp -r packaging/linux/icons "$out/share/"
    install -Dm644 LICENSE "$out/share/doc/kitab/copyright"
    install -Dm644 NOTICE "$out/share/doc/kitab/NOTICE"

    substituteInPlace "$out/share/thumbnailers/dev.t21.kitab.thumbnailer" \
      --replace-fail 'TryExec=kitab' "TryExec=$out/bin/kitab" \
      --replace-fail 'Exec=kitab --thumbnail' "Exec=$out/bin/kitab --thumbnail"

    runHook postInstall
  '';

  postFixup = ''
    patchelf "$out/bin/.kitab-unwrapped" --add-rpath "${lib.makeLibraryPath runtimeLibs}"
    makeBinaryWrapper "$out/bin/.kitab-unwrapped" "$out/bin/kitab" \
      --prefix PATH : "${
        lib.makeBinPath [
          xdg-utils
          zenity
        ]
      }"

    substituteInPlace "$out/share/applications/dev.t21.kitab.desktop" \
      --replace-fail 'Exec=kitab' "Exec=$out/bin/kitab"
    desktop-file-validate "$out/share/applications/dev.t21.kitab.desktop"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Fast, native reader for PDF, ebooks, comics and Markdown";
    homepage = "https://github.com/t21dev/kitab";
    changelog = "https://github.com/t21dev/kitab/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "kitab";
    maintainers = with lib.maintainers; [ lonerOrz ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
  };
})
