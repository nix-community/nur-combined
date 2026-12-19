# Prebuilt .NET app; package the upstream portable tarball.
{
  lib,
  stdenv,
  src,
  version,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  icu,
  fontconfig,
  libx11,
  libice,
  libsm,
  zlib,
  libsecret,
  openssl,
}:

let
  # Runtime libraries loaded by the .NET/Avalonia host (some via dlopen).
  runtimeLibs = [
    stdenv.cc.cc.lib
    icu
    fontconfig
    libx11
    libice
    libsm
    zlib
    libsecret
    openssl
  ];
in

stdenv.mkDerivation (finalAttrs: {
  pname = "nexacl";
  inherit version src;

  sourceRoot = "Nexa";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = [ fontconfig ];

  desktopItems = [
    (makeDesktopItem {
      name = "nexacl";
      exec = "nexacl %U";
      icon = "nexacl";
      desktopName = "Nexa";
      comment = finalAttrs.meta.description;
      categories = [ "Game" ];
      startupWMClass = "Nexa.Desktop";
    })
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/nexacl
    cp -a . $out/lib/nexacl/

    makeWrapper $out/lib/nexacl/Nexa.Desktop $out/bin/nexacl \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
      --prefix PATH : ${lib.makeBinPath [ libsecret ]}

    install -Dm644 $out/lib/nexacl/Assets/icon.png \
      $out/share/icons/hicolor/256x256/apps/nexacl.png

    runHook postInstall
  '';

  meta = {
    description = "Cross-platform Minecraft launcher (NexaCL Firefly)";
    homepage = "https://github.com/Nexa-MC/NexaCL";
    changelog = "https://github.com/Nexa-MC/NexaCL/releases";
    license = lib.licenses.asl20;
    mainProgram = "nexacl";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
