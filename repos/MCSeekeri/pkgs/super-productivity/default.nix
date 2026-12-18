{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  makeDesktopItem,
  copyDesktopItems,
  makeWrapper,
  electron,
  glib,
  gtk3,
  libdrm,
  libuuid,
  libxkbcommon,
  nspr,
  nss,
  libx11,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxcb,
  zlib,
  libgbm,
  alsa-lib,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "super-productivity";
  version = "20.3.2";

  src = fetchurl {
    url = "https://github.com/super-productivity/super-productivity/releases/download/v${finalAttrs.version}/superProductivity-amd64.deb";
    hash = "sha256-8BysjMoKi9QVm7HtcMTfSaHIxA3lLBr69PJo5Puf2to=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = [
    glib
    gtk3
    libdrm
    libuuid
    libxkbcommon
    nspr
    nss
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxcb
    zlib
    libgbm
    alsa-lib
  ];

  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    runHook preUnpack
    mkdir -p build
    dpkg-deb -x $src build
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/share
    cp -r build/opt $out/
    cp -r build/usr/share/icons $out/share/
    cp build/usr/share/applications/*.desktop $out/share/applications/ 2>/dev/null || true

    makeWrapper ${lib.getExe electron} $out/bin/super-productivity \
      --set NODE_ENV production \
      --add-flags "$out/opt/Super Productivity/resources/app.asar" \
      --add-flags "--no-sandbox" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "super-productivity";
      desktopName = "Super Productivity";
      comment = "To-do list & time tracker for professionals";
      exec = "super-productivity";
      icon = "super-productivity";
      categories = [
        "Utility"
        "Office"
      ];
    })
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "v(.*)"
    ];
  };

  meta = {
    description = "To-do list & time tracker for professionals and freelancers";
    homepage = "https://super-productivity.com";
    changelog = "https://github.com/super-productivity/super-productivity/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "super-productivity";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryBytecode ];
    maintainers = with lib.maintainers; [ MCSeekeri ];
  };
})
