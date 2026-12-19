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
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "unpaxer";
  inherit version src cargoHash;
  __structuredAttrs = true;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    libarchive
    libjpeg_turbo
    xz
    zstd
  ];

  buildFeatures = [ "zstd/pkg-config" ];

  postInstall = ''
    install -Dm644 -t "$out/share/doc/unpaxer" LICENSE NOTICE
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
