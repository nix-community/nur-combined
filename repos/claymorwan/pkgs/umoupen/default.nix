{
  lib,
  stdenv,
  fetchzip,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  imagemagick,
  makeDesktopItem,
  # copyDesktopItems,
  libx11,
  libxcursor,
  libxfixes,
  libxi,
  libGL,
  alsa-lib,
  ffmpeg-headless,
  sqlite,
  nix-update-script,
  extraPkgs ? [],
  extraLibrary ? [],
}:

let
  runtimeDeps = [
    ffmpeg-headless
  ]
  ++ extraPkgs;

  libDeps = [
    sqlite.out
  ]
  ++ extraLibrary;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "umoupen";
  version = "0.9.67";

  src = fetchzip {
    url = "https://github.com/umousoft/umoupen-releases/releases/download/v${finalAttrs.version}/Umoupen-linux-x86_64.tar.gz";
    hash = "sha256-tK4mZP74wyUOYWJlwRDXtz3EqC4eMbKy965+Vwcq0ms=";
  };

  icon = fetchurl {
    url = "https://umoupen.app/icon.png";
    hash = "sha256-oQfrSibElvHJLHprZx8P51McRm7PLYVcxQwGUwab/lI=";
  };

  desktopItems = makeDesktopItem {
    name = "umoupen";
    desktopName = "Umoupen";
    comment = "Animate and draw";
    exec = "umoupen %F";
    icon = "umoupen";
    startupWMClass = "Umoupen";
    terminal = false;
    categories = [
      "Graphics"
      "2DGraphics"
      "RasterGraphics"
      "VectorGraphics"
    ];
  };

  nativeBuildInputs = [
    # copyDesktopItems
    autoPatchelfHook
    makeWrapper
    imagemagick
  ];

  buildInputs = [
    libx11
    libxcursor
    libxfixes
    libxi
    libGL
    alsa-lib
  ];

  installPhase = ''
    mkdir -p $out/bin

    install -Dm755 Umoupen $out/bin/umoupen

    for size in 16 24 32 48 64 128 256 512; do
      mkdir -p $out/share/icons/hicolor/"$size"x"$size"/apps
      magick ${finalAttrs.icon} -resize "$size"x"$size" $out/share/icons/hicolor/"$size"x"$size"/apps/${finalAttrs.pname}.png
    done

    cp -r ${finalAttrs.desktopItems}/share $out 

    wrapProgram $out/bin/umoupen \
      --prefix PATH : ${lib.makeBinPath runtimeDeps} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath libDeps}
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version-regex=v(\\d+\\.\\d+\\.\\d+)" ];
  };

  meta = {
    description = "An app for drawing and animation";
    homepage = "https://umoupen.app";
    license = lib.licenses.unfree;
    maintainers = with lib.maintainers; [ claymorwan ];
    mainProgram = "umoupen";
    platforms = lib.platforms.linux;
  };
})
