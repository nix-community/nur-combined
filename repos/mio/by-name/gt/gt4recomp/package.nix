{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  cmake,
  clang,
  coreutils,
  ninja,
  SDL2,
  zlib,
  python3,
  writeShellApplication,
  gt4,
  image ? gt4,
}:

let
  version = "0-unstable-2026-11-12";
  rev = "d8a0a452274447b8e1da984bba1a82f7716e3e8f";
  source = fetchFromGitHub {
    owner = "snuri00";
    repo = "ps2-web-recomp";
    inherit rev;
    hash = "sha256-chIi5zDpRGNBoEFR7RAGB/hNd4VXDKql+7urH0do/38=";
  };
  wgpuNative = fetchzip {
    url = "https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip";
    hash = "sha256-/EJ6yy1PETqcny5d2ZM2ZJ5VgVTDvqGaSSmIvqamcwM=";
    stripRoot = false;
  };
  tools = stdenv.mkDerivation {
    pname = "ps2-web-recomp-tools";
    inherit version;
    src = source;
    nativeBuildInputs = [
      clang
      cmake
      ninja
    ];
    buildInputs = [ zlib ];
    dontConfigure = true;
    buildPhase = ''
      runHook preBuild
      cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=${clang}/bin/clang++
      ninja -C build eerecomp vurecomp
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"
      cp build/eerecomp build/vurecomp "$out/bin/"
      runHook postInstall
    '';
  };
  runtime = writeShellApplication {
    name = "gt4recomp";
    runtimeInputs = [
      clang
      cmake
      coreutils
      ninja
      python3
      stdenv.cc
      SDL2
      zlib
    ];
    text = ''
      if [ "$#" -eq 1 ] && [ "$1" = --help ]; then
        cat <<'HELP'
      Build and run the native Linux GT4Recomp from a PS2 disc image.

      Usage: gt4recomp [path/to/Gran-Turismo-4.iso] [port.sh options]

      The packaged GT4 image is used by default. Pass another ISO to override
      it. The first run recompiles the game and can take a while. Generated
      game code stays in a writable per-image workspace under $XDG_DATA_HOME/gt4recomp.
      Set GT4RECOMP_HOME to change the workspace base directory.
      HELP
        exit 0
      fi

      if [ "$#" -gt 0 ] && [[ "$1" != -* ]]; then
        iso="$(realpath "$1")"
        shift
      else
        ${
          if image == null then
            ''
              echo "usage: gt4recomp /path/to/Gran-Turismo-4.iso [port.sh options]" >&2
              exit 2
            ''
          else
            "iso=${lib.escapeShellArg (toString image)}"
        }
      fi

      image_key="$(printf '%s' "$iso" | sha256sum | cut -c1-16)"
      workspace="''${GT4RECOMP_HOME:-''${XDG_DATA_HOME:-$HOME/.local/share}/gt4recomp}/''${image_key}"
      if [ ! -x "$workspace/scripts/port.sh" ]; then
        mkdir -p "$workspace"
        cp -R ${source}/. "$workspace/"
        chmod -R u+w "$workspace"
      fi

      mkdir -p "$workspace/third_party/wgpu-native" "$workspace/build/tools"
      if [ ! -f "$workspace/third_party/wgpu-native/lib/libwgpu_native.a" ]; then
        cp -R ${wgpuNative}/. "$workspace/third_party/wgpu-native/"
      fi
      cp ${tools}/bin/eerecomp ${tools}/bin/vurecomp "$workspace/build/tools/"
      export CMAKE_PREFIX_PATH="${SDL2}''${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"
      "$workspace/scripts/port.sh" gt4 "$iso" "$@" --native-only

      elf="$workspace/games/gt4/core.elf"
      if [ ! -f "$elf" ]; then
        echo "GT4 core executable was not generated from this disc image" >&2
        exit 1
      fi
      exec "$workspace/build/native-gt4/ps2run" "$elf" \
        --disc "$workspace/games/gt4/disc.iso" \
        --memcard "$workspace/games/gt4/gt4.ps2" --window
    '';
  };
in
stdenv.mkDerivation {
  pname = "gt4recomp";
  inherit version;
  dontUnpack = true;
  dontBuild = true;
  passthru = { inherit image; };
  installPhase = ''
    mkdir -p "$out/bin"
    ln -s ${runtime}/bin/gt4recomp "$out/bin/gt4recomp"
  '';
  meta = {
    description = "Linux static recompiler and native runner for Gran Turismo 4";
    longDescription = ''
      Uses the Linux native runner from ps2-web-recomp to generate and build
      Gran Turismo 4. The default ISO is supplied by the gt4 package; pass a
      different image argument to override it or set image = null to require
      an ISO path at run time. Generated files remain in a writable workspace.
    '';
    homepage = "https://github.com/snuri00/ps2-web-recomp";
    license = with lib.licenses; [
      mit
      bsd2
    ];
    mainProgram = "gt4recomp";
    platforms = [ "x86_64-linux" ];
  };
}
