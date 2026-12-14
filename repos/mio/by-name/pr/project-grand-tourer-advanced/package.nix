{
  lib,
  clangStdenv,
  fetchzip,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  python3,
  SDL2,
  glslang,
  spirv-cross,
  vulkan-headers,
  vulkan-loader,
  makeWrapper,
  generatedGameData ? null,
}:

let
  version = "0.1.0-unstable-2026-12-14";
  rev = "7b35663a4baa33049ec5b023f3c02b0e0151f0a8";
  src = fetchzip {
    url = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced/archive/${rev}.tar.gz";
    hash = "sha256-bswuKrQSoQEIZBKZYQA9tc8LXkZKYow4pLtXoV4My2I=";
  };
  # The submodule commit the release's .gitmodules pins (ps3recomp v0.18.0).
  ps3recomp = fetchFromGitHub {
    owner = "sp00nznet";
    repo = "ps3recomp";
    rev = "4e8f3ca87a3e1d87bb83b8b7e9348fe2685cd514";
    hash = "sha256-Wkapb4/blCSu2bauwfBqb4UcQRHq3BJCvppO7xgsAyU=";
  };
in
clangStdenv.mkDerivation {
  pname = "project-grand-tourer-advanced";
  inherit version src;

  # Upstream's source tree is the Windows/D3D12 port. linux-port.patch wires the
  # host runner and the build to ps3recomp's Vulkan RSX backend instead; see the
  # patch header for the list of changes.
  patches = [ ./linux-port.patch ];

  postUnpack = ''
    # The archive carries an empty ps3recomp/ (the submodule) in its place.
    rm -rf "$sourceRoot/ps3recomp"
    cp -a ${ps3recomp} "$sourceRoot/ps3recomp"
    chmod -R u+w "$sourceRoot/ps3recomp"
  '';

  postPatch = ''
    # patches/*.patch in the release were generated on a Windows checkout
    # (CRLF). Normalise each patch and the files it touches to LF first, or
    # GNU patch rejects the hunks on a POSIX tree.
    applyGt6Patch() {
      sed 's/\r$//' "$1" > "$TMPDIR/gt6.patch"
      sed -n 's|^+++ b/||p' "$TMPDIR/gt6.patch" | sort -u | while read -r f; do
        if [ -f "ps3recomp/$f" ]; then
          sed -i 's/\r$//' "ps3recomp/$f"
        fi
      done
      patch -d ps3recomp -p1 --forward --silent < "$TMPDIR/gt6.patch"
    }
    for patchFile in patches/*.patch; do
      applyGt6Patch "$patchFile"
    done
    patch -d ps3recomp -p1 --forward --silent \
      < ${./ps3recomp-linux-live-draw-stubs.patch}

    # The port runs lifted game code; the lift is made from the player's own
    # disc and cannot be shipped. generatedGameData is a directory with
    # recompiled/ and prx_src/ from BUILD.md steps 3 and 3b.
    ${lib.optionalString (generatedGameData == null) ''
      echo "Set generatedGameData to a directory with recompiled/ and prx_src/ lifted from your own GT6 disc (BUILD.md steps 3 and 3b)." >&2
      exit 1
    ''}
    ${lib.optionalString (generatedGameData != null) ''
      cp -a ${generatedGameData}/recompiled/. recompiled/
      cp -a ${generatedGameData}/prx_src/. prx_src/
    ''}
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
    makeWrapper
  ];
  buildInputs = [
    SDL2
    glslang
    spirv-cross
    vulkan-headers
    vulkan-loader
  ];

  cmakeFlags = [
    "-DPS3RECOMP_RSX_VULKAN=ON"
    "-DPS3RECOMP_VULKAN_INCLUDE_DIR=${lib.getDev vulkan-headers}/include"
    "-DCMAKE_BUILD_TYPE=Release"
  ];

  postInstall = ''
    wrapProgram "$out/bin/GT6Recomp" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          vulkan-loader
          SDL2
        ]
      }
  '';

  meta = {
    description = "WIP Linux Vulkan build of Project Grand Tourer Advanced (GT6 static recompilation)";
    homepage = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "GT6Recomp";
  };
}
