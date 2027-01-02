{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  fontconfig,
  freetype,
  openssl,
  libxkbcommon,
  libxcb,
  pipewire,
  wayland,
  libva,
  libdrm,
  libgbm,
  libpulseaudio,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "mark-shot";
  version = "0.2.11";

  src = fetchurl {
    url = "https://github.com/jswysnemc/mark-shot/releases/download/v${finalAttrs.version}/mark-shot-native-${finalAttrs.version}-linux-x86_64.tar.gz";
    hash = "sha256-0aR+oHqhFSx/DBukdMbqzfjAtvVLj76EJHwEtwnP0eQ=";
  };

  nativeBuildInputs = [ autoPatchelfHook makeWrapper ];
  buildInputs = [
    stdenv.cc.cc.lib
    fontconfig
    freetype
    openssl
    libxkbcommon
    libxcb
    pipewire
    wayland
    libva
    libdrm
    libgbm
    libpulseaudio
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    cp -r usr/{lib,share} "$out/"
    makeWrapper "$out/lib/mark-shot/mark-shot" "$out/bin/mark-shot" \
      --prefix LD_LIBRARY_PATH : "/run/opengl-driver/lib:${lib.makeLibraryPath finalAttrs.buildInputs}"
    runHook postInstall
  '';

  meta = {
    description = "Screenshot, annotation and screen recording tool";
    homepage = "https://github.com/jswysnemc/mark-shot";
    license = with lib.licenses; [ mit asl20 ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "mark-shot";
  };
})
