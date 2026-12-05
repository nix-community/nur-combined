{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  cmake,
  ninja,
  pkg-config,
  git,
  python3,
  qt6,
  vulkan-loader,
  SDL2,
}:

let
  ffmpegPrebuilt = fetchzip {
    url = "https://github.com/KytyPS5/ext-ffmpeg-core/releases/download/9ac4cfd195f1/ffmpeg-linux-x64.zip";
    hash = "sha256-MX8Rifr6CvFFkm0IAmJPNGzLb8FG5HJJUKO/l0zegko=";
    stripRoot = false;
  };
in
stdenv.mkDerivation {
  pname = "rygt";
  version = "0-unstable-2026-12-05";

  src = fetchFromGitHub {
    owner = "RyGT-Team";
    repo = "RyGT";
    rev = "faa651b55d0e1cba177cd85b7aeab5720259edaf";
    hash = "sha256-imIHxbstLvBzLLVc2iUXUfKc1yWR6CGEk79Mx/ofLxM=";
    fetchSubmodules = true;
  };

  patches = [ ./patches/linux-dynamic-linking.patch ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    git
    python3
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    vulkan-loader
    SDL2
  ];

  cmakeFlags = [
    "-DRTY_BUILD_GUI=ON"
    "-DBUILD_TESTING=OFF"
    "-DRTY_ENABLE_LTO=OFF"
    "-DFFMPEG_PREBUILT_DIR=${ffmpegPrebuilt}"
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 core/relinker/ryty $out/bin/ryty
    install -Dm755 app/gui/ryty-gui $out/bin/ryty-gui
    runHook postInstall
  '';

  meta = {
    description = "PlayStation 4 and PlayStation 5 emulator focused on Gran Turismo";
    homepage = "https://github.com/RyGT-Team/RyGT";
    license = lib.licenses.gpl2Only;
    mainProgram = "ryty-gui";
    platforms = lib.platforms.linux;
  };
}
