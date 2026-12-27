{
  lib,
  stdenv,
  fetchurl,
  coreutils,
  SDL2,
  libGL,
  alsa-lib,
  ### X11 libraries: top-level names preferred, xorg.* defaults for older
  ### channels (CI still evaluates nixos-24.05, which lacks the top-level
  ### libx* names) — same pattern as pkgs/tools/bizhawk.
  xorg,
  libx11 ? xorg.libX11,
  libxext ? xorg.libXext,
  libxi ? xorg.libXi,
  libxrandr ? xorg.libXrandr,
  libxcursor ? xorg.libXcursor,
  libxfixes ? xorg.libXfixes,
  libxscrnsaver ? xorg.libXScrnSaver,
  wayland,
  libxkbcommon,
}:

let
  version = "1.221";

  ### BigPEmu only NEEDED-links libc/libstdc++/libm/libdl (verified with
  ### readelf on the 1.221 binary): SDL2 and friends are dlopen'ed at
  ### runtime, so they (and the X11/Wayland/ALSA libraries SDL2 dlopens
  ### in turn) are supplied through the wrapper's LD_LIBRARY_PATH.
  runtimeLibs = [
    SDL2
    libGL
    alsa-lib
    libx11
    libxext
    libxi
    libxrandr
    libxcursor
    libxfixes
    libxscrnsaver
    wayland
    libxkbcommon
  ];
in
stdenv.mkDerivation {
  pname = "bigpemu";
  inherit version;

  src = fetchurl {
    url = "https://richwhitehouse.com/jaguar/builds/BigPEmu_Linux64_v${lib.replaceStrings ["."] [""] version}.tar.gz";
    hash = "sha256-wP9hDyHV9VwBxATvmR2J92mls7iTyFcMAzvO9EEh7lc=";
  };

  nativeBuildInputs = [ ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share $out/bin
    cp -a . $out/share/bigpemu

    cat > $out/bin/bigpemu <<'WRAPPER'
    #!${stdenv.shell}
    set -e

    selfPath="$(${coreutils}/bin/realpath "$0")"
    SHARE_DIR="$(${coreutils}/bin/realpath "''${selfPath%/*}/..")/share/bigpemu"

    export LD_LIBRARY_PATH="${lib.makeLibraryPath runtimeLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    cd "$SHARE_DIR"
    exec "$SHARE_DIR/bigpemu" "$@"
    WRAPPER
    chmod +x $out/bin/bigpemu

    runHook postInstall
  '';

  meta = {
    description = "Atari Jaguar emulator (proprietary freeware binary, fetched from the official site at build time)";
    homepage = "https://richwhitehouse.com/jaguar";
    license = lib.licenses.unfreeRedistributable;
    mainProgram = "bigpemu";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
