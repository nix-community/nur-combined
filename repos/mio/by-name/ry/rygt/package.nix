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
  patchelf,
  qt6,
  vulkan-loader,
  alsa-lib,
  libx11,
  libxext,
  libxrandr,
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

  patches = [
    ./patches/linux-dynamic-linking.patch
    ./patches/linux-socket.patch
    ./patches/linux-runtime.patch
    ./patches/linux-prx-runpath.patch
  ];

  postPatch = ''
    substituteInPlace core/relinker/cli/include/Cli.hpp \
      --replace-fail /lib64/ld-linux-x86-64.so.2 '${stdenv.cc.bintools.dynamicLinker}'
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    git
    python3
    patchelf
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    vulkan-loader
    alsa-lib
    libx11
    libxext
    libxrandr
  ];

  cmakeFlags = [
    "-DCMAKE_BUILD_RPATH_USE_ORIGIN=ON"
    "-DSDL_ALSA_SHARED=OFF"
    "-DSDL_X11_SHARED=OFF"
    "-DRTY_BUILD_GUI=ON"
    "-DBUILD_TESTING=OFF"
    "-DRTY_ENABLE_LTO=OFF"
    "-DFFMPEG_PREBUILT_DIR=${ffmpegPrebuilt}"
  ];

  ninjaFlags = [
    "ryty"
    "ryty-gui"
    "libs"
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 core/relinker/ryty $out/bin/ryty
    install -Dm755 app/gui/ryty-gui $out/bin/ryty-gui
    install -Dm755 -t "$out/lib/rygt" core/libs/libs/*.prx
    runHook postInstall
  '';

  postFixup = ''
    # SDL loads Vulkan by soname at runtime.
    patchelf --add-rpath "${lib.getLib vulkan-loader}/lib" "$out/lib/rygt/libSceAgcDriver.prx"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export PYTHONPATH="$PWD/../core/relinker/tests"
    python -c 'from pathlib import Path; from ElfFixture import make_elf; Path("fixture.elf").write_bytes(make_elf("test_nid"))'
    "$out/bin/ryty" --target linux --ps5 --skip-syscall-check --skip-sce-module --verify fixture.elf ported.elf
    readelf -lW ported.elf | grep -F '${stdenv.cc.bintools.dynamicLinker}'
    python ${./test-linux-runtime.py} "$out/lib/rygt"
    runHook postInstallCheck
  '';

  meta = {
    description = "Native relinker and runtime libraries for PlayStation 4 and PlayStation 5 executables";
    homepage = "https://github.com/RyGT-Team/RyGT";
    license = lib.licenses.gpl2Only;
    mainProgram = "ryty-gui";
    platforms = [ "x86_64-linux" ];
  };
}
