{
  lib,
  src,
  version,
  cargoHash,
  rustPlatform,
  pkg-config,
  libarchive,
  libjpeg_turbo,
  xz,
  zstd,
  versionCheckHook,
  makeWrapper,
  python3,
  tesseract5,
  dejavu_fonts,
  binwalk,
}:

let
  python = python3.withPackages (ps: [
    ps.numpy
    ps.pillow
  ]);
  tesseract = tesseract5.override { enableLanguages = [ "eng" ]; };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "unpaxer";
  inherit version src cargoHash;
  __structuredAttrs = true;

  nativeBuildInputs = [
    pkg-config
    makeWrapper
  ];
  buildInputs = [
    libarchive
    libjpeg_turbo
    xz
    zstd
  ];

  buildFeatures = [ "zstd/pkg-config" ];

  postInstall = ''
    install -Dm644 -t "$out/share/doc/unpaxer" LICENSE NOTICE
    wrapProgram "$out/bin/unpaxer" \
      --set UNPAXER_PYTHON "${python}/bin/python3" \
      --set UNPAXER_OCR_FONT "${dejavu_fonts}/share/fonts/truetype/DejaVuSansMono-Bold.ttf" \
      --prefix PATH : ${
        lib.makeBinPath [
          tesseract
          binwalk
        ]
      }
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Recursive extractor for archives and embedded files";
    homepage = "https://github.com/Kris-Taileer/UNpaXer";
    changelog = "${finalAttrs.meta.homepage}/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Plus;
    maintainers = [
      {
        name = "Kris Taileer";
        github = "Kris-Taileer";
      }
    ];
    mainProgram = "unpaxer";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
})
