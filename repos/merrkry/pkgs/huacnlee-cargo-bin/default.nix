{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeBinaryWrapper,
  versionCheckHook,
  zlib,
  libsecret,
}:

stdenv.mkDerivation (finalAttrs: {
  __structuredAttrs = true;

  pname = "huacnlee-cargo-bin";
  version = "0.103.0-2";

  src = fetchurl {
    url = "https://github.com/huacnlee/cargo/releases/download/v${finalAttrs.version}/cargo-${finalAttrs.version}-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-el61KWOZ+3h5THC0MOvvKtpTzIjsy7Ag+rQkF+1xGK8=";
  };

  sourceRoot = ".";
  strictDeps = true;
  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeBinaryWrapper
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    zlib
  ];

  # cargo-credential-libsecret loads libsecret-1.so.0 via dlopen at runtime.
  runtimeDependencies = [ libsecret ];

  installPhase = ''
    runHook preInstall

    install -Dm755 cargo "$out/bin/cargo"
    # Prevent release builds from spawning background self-updates.
    wrapProgram "$out/bin/cargo" \
      --set CARGO_FORK_AUTO_UPDATE 0

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  meta = {
    description = "Fork of Cargo tuned for fast local builds and a bounded disk footprint";
    homepage = "https://huacnlee.github.io/cargo";
    changelog = "https://github.com/huacnlee/cargo/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      mit
      asl20
    ];
    maintainers = with lib.maintainers; [ merrkry ];
    mainProgram = "cargo";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
