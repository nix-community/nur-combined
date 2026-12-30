{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  buildFHSEnv,
  bashInteractive,
  coreutils,
  alsa-lib,
  freetype,
  fontconfig,
  lcms2,
  libjpeg_turbo,
  libbsd,
  libxml2,
  zlib,
  libGL,
  vulkan-loader,
  util-linux,
  libx11,
  libxext,
  libxi,
  libxrender,
  libxtst,
  gtk3,
  glib,
  gdk-pixbuf,
  cairo,
  pango,
  atk,
  ffmpeg-full,
  yt-dlp,
  mediainfo,
  dvdauthor,
  exiftool,
  mkvtoolnix-cli,
  _7zz,
  xdg-utils,
}:

let
  unwrapped = stdenv.mkDerivation rec {
    pname = "shutter-encoder-unwrapped";
    version = "20.6";

    src = fetchurl {
      name = "shutter-encoder-${version}-linux-64bits.deb";
      url = "https://www.shutterencoder.com/Shutter%20Encoder%20${version}%20Linux%2064bits.deb";
      hash = "sha256-QeCfgSVWaReZlavVHadj8mgj+0Hzca0NfkyFhWULzaA=";
    };

    # libraries needed both at build time and at runtime
    runtimeLibs = [
      libx11
      libxext
      libxi
      libxrender
      libxtst
      libGL
      vulkan-loader
      alsa-lib
      fontconfig
      freetype
    ];

    nativeBuildInputs = [
      dpkg
      autoPatchelfHook
      makeWrapper
    ];

    buildInputs = runtimeLibs ++ [
      lcms2
      libjpeg_turbo
      libbsd
      libxml2
      zlib
      util-linux
      stdenv.cc.cc.lib
    ];

    autoPatchelfIgnoreMissingDeps = true;

    sourceRoot = "root";
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin $out/share/applications $out/share/icons/hicolor/256x256/apps
      cp -r opt $out/

      app="$out/opt/shutter-encoder"

      makeWrapper "$app/bin/Shutter Encoder" $out/bin/shutter-encoder \
        --unset WAYLAND_DISPLAY \
        --set _JAVA_AWT_WM_NONREPARENTING 1 \
        --prefix LD_LIBRARY_PATH : ${
          lib.makeLibraryPath (
            runtimeLibs
            ++ [
              gtk3
              glib
              gdk-pixbuf
              cairo
              pango
              atk
            ]
          )
        } \
        --prefix PATH : ${
          lib.makeBinPath [
            ffmpeg-full
            yt-dlp
            mediainfo
            dvdauthor
            exiftool
            mkvtoolnix-cli
            _7zz
            xdg-utils
          ]
        }

      cp "$app/lib/Shutter_Encoder.png" \
        $out/share/icons/hicolor/256x256/apps/shutter-encoder.png

      cat > $out/share/applications/shutter-encoder.desktop <<EOF
      [Desktop Entry]
      Name=Shutter Encoder
      Comment=Video, audio and image converter
      Exec=shutter-encoder %F
      Icon=shutter-encoder
      Terminal=false
      Type=Application
      Categories=AudioVideo;Video;
      EOF

      runHook postInstall
    '';
  };
in
buildFHSEnv {
  pname = "shutter-encoder";
  inherit (unwrapped) version;

  # /bin/bash (and a normal FHS layout) now exists inside this environment
  targetPkgs = _: [
    unwrapped
    bashInteractive
    coreutils
  ];
  runScript = "shutter-encoder";

  # expose the launcher entry and icon
  extraInstallCommands = ''
    mkdir -p $out/share
    ln -s ${unwrapped}/share/applications $out/share/applications
    ln -s ${unwrapped}/share/icons $out/share/icons
  '';

  meta = {
    description = "Video, audio and image converter built on FFmpeg";
    homepage = "https://www.shutterencoder.com";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "shutter-encoder";
  };
}
