{
  fetchFromGitHub,
  lib,
  nix-update-script,
  replaceVars,
  stdenv,

  gtk3,
  libdecor,
  libepoxy,
  libxcb-image,
  libxcb-keysyms,
  libxcb-render-util,
  libxcb-wm,
  libxkbcommon,
  pkg-config,
  wayland-scanner,
  autoPatchelfHook,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "swell-wayland";
  version = "0-unstable-2026-12-24";
  src = fetchFromGitHub {
    owner = "zx2c4";
    repo = "WDL-wayland";
    rev = "dedd6362a199b677e1dc7877123816d6bdedd424";
    hash = "sha256-rz+UE0Ohf8C1uvLfAyJiKkzBQzOzOmW/tT0227EzDwY=";
  };
  sourceRoot = "source/WDL/swell";

  patches = [ (replaceVars ./wayland_core_path.patch { inherit wayland-scanner; }) ];

  nativeBuildInputs = [
    pkg-config
    wayland-scanner
    autoPatchelfHook
  ];

  buildInputs = [
    gtk3
    libdecor
    libepoxy
    libxcb-image
    libxcb-keysyms
    libxcb-render-util
    libxcb-wm
    libxkbcommon
  ];

  makeFlags = [ "WAYLAND=1" ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib

    patchelf \
      ${lib.concatMapStringsSep " " (x: "--add-needed ${x}") [
        "libGL.so.1"
        "libX11-xcb.so.1"
        "libX11.so.6"
        "libcairo.so.2"
        "libdecor-0.so.0"
        "libfontconfig.so.1"
        "libfreetype.so.6"
        "libgdk-3.so.0"
        "libgdk_pixbuf-2.0.so.0"
        "libgdk_pixbuf-2.0.so.0"
        "libgio-2.0.so.0"
        "libglib-2.0.so.0"
        "libgobject-2.0.so.0"
        "libgobject-2.0.so.0"
        "libpango-1.0.so.0"
        "libwayland-client.so.0"
        "libxcb-icccm.so.4"
        "libxcb-image.so.0"
        "libxcb-keysyms.so.1"
        "libxcb-render-util.so.0"
        "libxcb-xinput.so.0"
        "libxcb.so.1"
      ]} \
      libSwell.so

    cp libSwell.so $out/lib

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "Port of WDL's SWELL to Wayland, for use in REAPER";
    homepage = "https://git.zx2c4.com/WDL-wayland/";
    license = lib.licenses.zlib;
    platforms = lib.platforms.linux;
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
