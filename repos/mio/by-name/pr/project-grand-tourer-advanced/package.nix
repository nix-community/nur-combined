{
  lib,
  stdenv,
  fetchzip,
  cmake,
  ninja,
  pkg-config,
  SDL2,
  vulkan-headers,
  vulkan-loader,
  makeWrapper,
  generatedGameData ? null,
}:

let
  version = "0.1.0-unstable-2026-12-05";
  rev = "2d8668ff6264848c80e3f9630b58ea5c9e13c544";
  src = fetchzip {
    url = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced/archive/${rev}.tar.gz";
    hash = "sha256-iPzMhgVgoMS/SqTFSW4KFQIau4lg6dy2o8jUT2CYvaA=";
  };
  ps3recomp = fetchzip {
    url = "https://github.com/sp00nznet/ps3recomp/archive/4e8f3ca87a3e1d87bb83b8b7e9348fe2685cd514.tar.gz";
    hash = "sha256-Wkapb4/blCSu2bauwfBqb4UcQRHq3BJCvppO7xgsAyU=";
  };
in
stdenv.mkDerivation {
  pname = "project-grand-tourer-advanced";
  inherit version src;

  sourceRoot = "source";
  postUnpack = ''
    cp -a ${ps3recomp} "$sourceRoot/ps3recomp"
  '';

  patches = [ ./linux-vulkan-wip.patch ];

  postPatch = ''
    for patchFile in patches/*.patch; do
      patch -d ps3recomp -p1 < "$patchFile"
    done
    if [ -z "${if generatedGameData == null then "" else toString generatedGameData}" ]; then
      echo "Set generatedGameData to a directory containing recompiled/ and prx_src/ lifted from your own GT6 disc." >&2
      exit 1
    fi
    cp -a ${generatedGameData}/recompiled/. recompiled/
    cp -a ${generatedGameData}/prx_src/. prx_src/
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    makeWrapper
  ];
  buildInputs = [
    SDL2
    vulkan-headers
    vulkan-loader
  ];

  cmakeFlags = [
    "-DPS3RECOMP_RSX_VULKAN=ON"
    "-DCMAKE_BUILD_TYPE=Release"
  ];

  postInstall = ''
    wrapProgram "$out/bin/GT6Recomp" \
      --set-default PS3RECOMP_VK_WINDOW 1 \
      --set-default RSX_LIVE_DRAW 0 \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ vulkan-loader ]}
  '';

  meta = {
    description = "WIP Linux Vulkan build of Project Grand Tourer Advanced";
    homepage = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "GT6Recomp";
  };
}
