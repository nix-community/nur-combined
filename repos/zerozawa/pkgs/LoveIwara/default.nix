{
  lib,
  flutter350,
  fetchFromGitHub,
  fetchurl,
  imagemagick,
  stdenvNoCC,
  unzip,
  xdg-utils,
  alsa-lib,
  libdisplay-info,
  libepoxy,
  libnotify,
  libxpresent,
  libxscrnsaver,
  mpv-unwrapped,
  sqlite,
}:

let
  # linux/frame_interp.cmake downloads the frame-interpolation component and its
  # ncnn/model inputs at configure time, which the sandbox blocks. Assemble the
  # same layout here (package zip + libncnn.so.1 by soname + RIFE model) and
  # hand it over through FRAME_INTERP_COMPONENT_DIR.
  frameInterpComponent = stdenvNoCC.mkDerivation {
    pname = "loveiwara-frame-interp-component";
    version = "1";

    packageZip = fetchurl {
      url = "https://github.com/FoxSensei001/LoveIwara/releases/download/frame-interp-1/frame_interp-linux-x64.zip";
      hash = "sha256-ja/LTIE5+B73ckluMSs5k3B16h4BH3uhIhf5Gjlu1ys=";
    };
    ncnnZip = fetchurl {
      url = "https://github.com/Tencent/ncnn/releases/download/20261020/ncnn-20261020-ubuntu-2204-shared.zip";
      hash = "sha256-0xUr8bwAA7QffMj1BjbfT6KMh+Y6+qIRIuX0v3WfUMo=";
    };
    modelBin = fetchurl {
      url = "https://raw.githubusercontent.com/nihui/rife-ncnn-vulkan/a7532fc3f9f8f008cd6eecd6f2ffe2a9698e0cf7/models/rife-v4.6/flownet.bin";
      hash = "sha256-8zTtImAUnOAYim3PBJhE6LDN2RLgHLz7Y1UxV9JQiVg=";
    };
    modelParam = fetchurl {
      url = "https://raw.githubusercontent.com/nihui/rife-ncnn-vulkan/a7532fc3f9f8f008cd6eecd6f2ffe2a9698e0cf7/models/rife-v4.6/flownet.param";
      hash = "sha256-ckVpWWvNHnufpQRVxgR3fr7Zl0bS70CqhuMbVyXxBTw=";
    };

    dontUnpack = true;
    nativeBuildInputs = [ unzip ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/models/rife-v4.6
      unzip -q $packageZip -d $out

      mkdir ncnn
      unzip -q $ncnnZip -d ncnn
      install -m755 ncnn/*/lib/libncnn.so.1.0.* $out/libncnn.so.1

      install -m644 $modelBin $out/models/rife-v4.6/flownet.bin
      install -m644 $modelParam $out/models/rife-v4.6/flownet.param

      test -f $out/manifest.json

      runHook postInstall
    '';
  };
in
flutter350.buildFlutterApplication (finalAttrs: {
  pname = "loveiwara";
  version = "0.9.0";

  src = fetchFromGitHub {
    owner = "FoxSensei001";
    repo = "LoveIwara";
    tag = finalAttrs.version;
    hash = "sha256-2V3sJ29DcboLQBsHO+PDSXUA3oyis04MfnIYAKGLPCw=";
  };

  pubspecLock = lib.importJSON ./pubspec.lock.json;
  customSourceBuilders.sqlite3 =
    { version, src, ... }:
    stdenvNoCC.mkDerivation {
      pname = "sqlite3";
      inherit version src;
      inherit (src) passthru;

      postPatch = ''
        substituteInPlace lib/src/hook/compile/description.dart \
          --replace-fail \
          'return fromGitHub(LibraryType.sqlite3);' \
          "return LookupSystem('sqlite3');"
      '';

      installPhase = ''
        runHook preInstall

        cp -r . "$out"

        runHook postInstall
      '';
    };

  customSourceBuilders.sqlite3_flutter_libs =
    { version, src, ... }:
    stdenvNoCC.mkDerivation {
      pname = "sqlite3_flutter_libs";
      inherit version src;
      inherit (src) passthru;

      dontBuild = true;

      installPhase = ''
        runHook preInstall

        cp -r . "$out"

        runHook postInstall
      '';
    };

  buildInputs = [
    alsa-lib
    libdisplay-info
    libepoxy
    libnotify
    libxpresent
    libxscrnsaver
    mpv-unwrapped
    sqlite
  ];
  nativeBuildInputs = [ imagemagick ];

  postPatch = ''
    substituteInPlace pubspec.yaml \
      --replace-fail 'version: 0.9.0+6' 'version: ${finalAttrs.version}+6' \
      --replace-fail '  flutter: 3.50.1' '  flutter: ">=3.50.1 <4.0.0"'
  '';

  env.CXXFLAGS = toString [ "-Wno-deprecated-literal-operator" ];

  # CMake installs the component with USE_SOURCE_PERMISSIONS and the Flutter
  # builder then moves the bundle around; store paths are read-only, so stage a
  # writable copy in the build tree first.
  preBuild = ''
    cp -r ${frameInterpComponent} frame-interp-component
    chmod -R u+w frame-interp-component
    export FRAME_INTERP_COMPONENT_DIR="$PWD/frame-interp-component"
  '';

  postInstall = ''
    install -Dm644 linux/i_iwara.desktop \
      $out/share/applications/i_iwara.desktop
    substituteInPlace $out/share/applications/i_iwara.desktop \
      --replace-fail 'Name=i_iwara' 'Name=Love Iwara' \
      --replace-fail 'Comment=i_iwara video player' \
        'Comment=Cross-platform third-party Iwara client'
    install -Dm644 assets/icon/launcher_icon_v2.png \
      $out/share/icons/hicolor/256x256/apps/i_iwara.png
    ${imagemagick}/bin/convert \
      $out/share/icons/hicolor/256x256/apps/i_iwara.png \
      -resize 256x256 \
      $out/share/icons/hicolor/256x256/apps/i_iwara.png

    # The Flutter builder passes this array to its Dart wrapper.
    gappsWrapperArgs+=(
      --prefix PATH : "${lib.makeBinPath [ xdg-utils ]}"
      --prefix LD_LIBRARY_PATH : "$out/app/$pname/lib"
      --suffix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          sqlite
          mpv-unwrapped
        ]
      }"
    )
  '';

  meta = {
    description = "The third-party Iwara client, everywhere";
    homepage = "https://github.com/FoxSensei001/LoveIwara";
    changelog = "https://github.com/FoxSensei001/LoveIwara/releases/tag/${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "i_iwara";
    platforms = lib.platforms.linux;
    # Bundles the prebuilt Flutter engine (libflutter_linux_gtk.so) plus plugin
    # and AOT snapshot .so files; same classification as nixpkgs' bluebubbles.
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode
    ];
  };
})
