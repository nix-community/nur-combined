{
  lib,
  stdenv,
  overrideCC,
  pkgsCross,
  fetchurl,
  runCommand,
  unzip,
  cmake,
  ninja,
  git,
  glslang,
  python3,
  rygt,
}:
let
  mingw = pkgsCross.mingw-ucrt-x86_64;
  # Guest entry points use the SysV ABI. GCC 16.2 emits SEH handler data for
  # these functions but skips their SEH prologues without this upstream fix.
  gcc = mingw.stdenv.cc.cc.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (fetchurl {
        url = "https://github.com/gcc-mirror/gcc/commit/b0f09b72d9e1783e8ccaf2d8c1c72b03e3973f0b.patch";
        hash = "sha256-846Z6OnRl8D2m9Qih5pPZePOJtjAJj9T/pakgJ6GFdk=";
      })
    ];
  });
  windowsStdenv = overrideCC mingw.stdenv (mingw.stdenv.cc.override { cc = gcc; });
  ffmpegArchive = fetchurl {
    url = "https://github.com/KytyPS5/ext-ffmpeg-core/releases/download/9ac4cfd195f1/ffmpeg-mingw-x64.zip";
    hash = "sha256-5L6ZOLMh2l9T4kjYrpR8mEOQ4J0PWftoVWRKlyEm4ms=";
  };
  ffmpeg = runCommand "rygt-windows-ffmpeg" { nativeBuildInputs = [ unzip ]; } ''
    mkdir -p "$out"
    unzip -q ${ffmpegArchive} -d "$out"
  '';
  nidPatcher = stdenv.mkDerivation {
    pname = "rygt-nid-patcher";
    inherit (rygt) version src;
    nativeBuildInputs = [
      cmake
      ninja
    ];
    postPatch = ''
      substituteInPlace CMakeLists.txt --replace-fail 'project(Ryty CXX)' \
        $'project(Ryty CXX)\nadd_subdirectory(core/libs)\nreturn()'
      substituteInPlace core/libs/CMakeLists.txt \
        --replace-fail 'target_compile_features(nid_patcher PRIVATE cxx_std_20)' \
        $'target_compile_features(nid_patcher PRIVATE cxx_std_20)\nreturn()'
    '';
    ninjaFlags = [ "nid_patcher" ];
    installPhase = ''
      install -Dm755 core/libs/nid_patcher "$out/bin/nid_patcher"
    '';
  };
in
windowsStdenv.mkDerivation {
  pname = "rygt-windows-runtime";
  inherit (rygt) version src;
  # The NID patcher rewrites PE exports after linking.
  dontStrip = true;

  nativeBuildInputs = [
    cmake
    ninja
    git
    python3
  ];
  buildInputs = [ mingw.windows.pthreads ];

  postPatch = ''
    # The winpthreads headers expose nanosleep64, which the C++ sleep helpers
    # can call even when GCC uses a different thread model.
    substituteInPlace CMakeLists.txt --replace-fail 'project(Ryty CXX)' \
      $'project(Ryty CXX)\nlink_libraries(winpthread)'

    # Patching PE exports is a build-time operation. Use the host build of the
    # same upstream tool so Wine is only needed when running the application.
    substituteInPlace core/libs/CMakeLists.txt \
      --replace-fail '$<TARGET_FILE:nid_patcher>' '${nidPatcher}/bin/nid_patcher'
    substituteInPlace core/libs/prx/libSceAgcDriver/{CMakeLists.txt,PostCompile.cmake} \
      --replace-fail '$<TARGET_FILE:glslang-standalone>' '${lib.getExe' glslang "glslang"}'
  '';

  cmakeFlags = [
    "-DBUILD_TESTING=OFF"
    "-DRTY_BUILD_GUI=OFF"
    "-DRTY_ENABLE_LTO=OFF"
    "-DFFMPEG_PREBUILT_DIR=${ffmpeg}"
  ];
  ninjaFlags = [
    "libs"
    "ryty"
    "ryty-wheel-probe"
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 -t "$out/bin" core/relinker/ryty.exe
    install -Dm755 -t "$out/bin" core/libs/prx/libScePad/ryty-wheel-probe.exe
    install -Dm755 -t "$out/lib/rygt" core/libs/libs/*.prx
    for dll in libgcc_s_seh-1.dll libstdc++-6.dll; do
      install -m755 "$($CXX -print-file-name="$dll")" "$out/bin/$dll"
    done
    install -m755 ${mingw.windows.pthreads}/bin/libwinpthread-1.dll "$out/bin/"
    install -m755 ${mingw.windows.mcfgthreads}/bin/libmcfgthread-2.dll "$out/bin/"
    runHook postInstall
  '';

  meta = {
    description = "RyGT converter and guest runtime cross-compiled for Windows x86-64";
    inherit (rygt.meta) homepage license;
    mainProgram = "ryty.exe";
    platforms = [ "x86_64-windows" ];
  };
}
