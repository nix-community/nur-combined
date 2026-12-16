{
  fetchFromGitHub,
  lib,
  nix-update-script,
  stdenv,

  copyDesktopItems,
  git,
  gtk3,
  juceCmakeHook,
  libjack2,
  libxi,
  makeDesktopItem,
  webkitgtk_4_1,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "partiels";
  version = "3.0.0";
  src = fetchFromGitHub {
    owner = "Ircam-Partiels";
    repo = "Partiels";
    rev = finalAttrs.version;
    hash = "sha256-U/mvRG4TAMXfIqS2XmZz1sB2Sh0JilexBz/C5gYHQzU=";
    fetchSubmodules = true;
  };

  nativeBuildInputs = [
    copyDesktopItems
    git
    juceCmakeHook
  ];

  cmakeFlags = [ "-DPARTIELS_BUILD_TAG=${finalAttrs.version}" ];

  buildInputs = [
    gtk3
    libjack2
    libxi
    webkitgtk_4_1
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{bin,lib/vamp}
    cp -r Partiels $out/libexec

    ln -s $out/libexec/Partiels $out/bin/Partiels
    ln -s $out/libexec/PlugIns/* $out/lib/vamp

    mkdir -p $out/share/icons/hicolor/512x512/apps
    ln -s $out/libexec/icon.png $out/share/icons/hicolor/512x512/apps/partiels.png

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "Partiels";
      exec = "Partiels";
      desktopName = "Partiels";
      categories = [ "Audio" ];
      icon = "partiels";
    })
  ];

  NIX_CFLAGS_COMPILE = [ "-Wno-error=format-security" ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--use-github-releases" ]; };

  meta = {
    description = "Partiels is an audio analysis application that allow you to explore the content and characteristics of sounds";
    homepage = "https://github.com/Ircam-Partiels/Partiels";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "Partiels";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
