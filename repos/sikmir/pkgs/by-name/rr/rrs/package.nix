{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  copyDesktopItems,
  makeDesktopItem,
  makeWrapper,
  pkg-config,
  qt6,
  curl,
  draco,
  glslang,
  ktx-tools,
  lua5_4,
  openal,
  sfml,
  sol2,
  vulkanscenegraph,
  vsgimgui,
  vsgxchange,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "rrs";
  version = "1.10.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "maisvendoo";
    repo = "RRS";
    tag = "v${finalAttrs.version}";
    hash = "sha256-zf6YTyTIlBrsoOUHFsauqAWpUukO34R2Lpj/NRaJKfQ=";
  };

  nativeBuildInputs = [
    cmake
    copyDesktopItems
    makeWrapper
    pkg-config
    qt6.qttools
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtserialbus
    qt6.qtwebengine
    curl
    draco
    glslang
    (ktx-tools.overrideAttrs (old: {
      src = fetchFromGitHub {
        owner = "KhronosGroup";
        repo = "KTX-Software";
        tag = "v5.0.0-rc2";
        hash = "sha256-Ib8Nnh0/TPwr6QlPewxFbkq/5ke1SRHLQsLcWWf4/Pc=";
      };
    }))
    lua5_4
    openal
    sfml
    sol2
    vulkanscenegraph
    vsgimgui
    vsgxchange
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "rrs-launcher";
      type = "Application";
      desktopName = "Russian Railway Simulator";
      icon = "RRS_logo";
      exec = "launcher";
      terminal = false;
      categories = [
        "Simulation"
      ];
    })
  ];

  noAuditTmpdir = true;

  postInstall = ''
    cp -r /build/source/{bin,lib,modules} $out
    cp -r $src/{cfg,data,docs,fonts,routes,themes} $out
    install -Dm644 $src/launcher/resources/images/RRS_logo.png -t $out/share/icons/hicolor/48x48/apps
  '';

  postFixup = ''
    for f in $out/bin/*; do
      wrapProgram $f \
        --prefix LD_LIBRARY_PATH : $out/lib
    done
  '';

  meta = {
    description = "Russian Railway Simulator";
    homepage = "https://github.com/maisvendoo/RRS";
    license = lib.licenses.gpl2;
    maintainers = [ lib.maintainers.sikmir ];
    platforms = lib.platforms.linux;
    skip.ci = stdenv.hostPlatform.isDarwin;
    mainProgram = "launcher";
  };
})
