{
  stdenv,
  lib,
  fetchFromGitHub,
  asterisk,
  opus,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "asterisk-codec-opus";
  version = "0-unstable-2015-07-29";

  src = fetchFromGitHub {
    owner = "traud";
    repo = "asterisk-opus";
    rev = "058319d6ad464c79bbea71cf589883af62a18548";
    hash = "sha256-7qdma5ZABxkOpsw8etaxX9W062Dy5c5X3D7JtAL8/NM=";
  };

  __structuredAttrs = true;
  strictDeps = true;

  buildInputs = [
    asterisk
    opus
  ];

  patches = [ ./channel-aware.patch ];

  dontConfigure = true;

  # The codec has no build system of its own; Asterisk's core patch is not
  # applied, only the out-of-tree module is built.
  buildPhase = ''
    runHook preBuild
    $CC -fPIC -shared -O2 -Wall \
      -DAST_MODULE='"codec_opus"' \
      -DAST_MODULE_SELF_SYM=__internal_codec_opus_self \
      -I${lib.getDev asterisk}/include \
      -I${lib.getDev opus}/include \
      -o codec_opus.so codecs/codec_opus.c \
      -L${opus}/lib -Wl,-rpath,${opus}/lib -lopus
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 codec_opus.so "$out/lib/asterisk/modules/codec_opus.so"
    runHook postInstall
  '';

  meta = {
    description = "Open source Opus codec for Asterisk, with channel-aware translators and codecs.conf settings";
    homepage = "https://github.com/traud/asterisk-opus";
    license = lib.licenses.gpl2Only;
    maintainers = with lib.maintainers; [ xddxdd ];
    platforms = [ "x86_64-linux" ];
  };
})
