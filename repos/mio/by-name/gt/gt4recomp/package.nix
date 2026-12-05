{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  cmake,
  clang,
  coreutils,
  ninja,
  bashInteractive,
  SDL2,
  libx11,
  vulkan-loader,
  zlib,
  python3,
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
in
stdenv.mkDerivation {
  pname = "gt4recomp";
  inherit version;
  src = source;

  nativeBuildInputs = [
    bashInteractive
    clang
    cmake
    coreutils
    ninja
    python3
  ];

  buildInputs = [
    SDL2
    libx11
    vulkan-loader
    zlib
  ];

  dontConfigure = true;

  prePatch = ''
    export PATH="${bashInteractive}/bin:$PATH"
  '';

  postPatch = ''
    patchShebangs scripts
  '';

  postUnpack = ''
    mkdir -p "$sourceRoot/build/tools" "$sourceRoot/third_party/wgpu-native"
    cp ${tools}/bin/eerecomp ${tools}/bin/vurecomp "$sourceRoot/build/tools/"
    cp -R ${wgpuNative}/. "$sourceRoot/third_party/wgpu-native/"
  '';

  buildPhase = ''
    runHook preBuild
    cd "$NIX_BUILD_TOP/$sourceRoot"
    test -x scripts/port.sh
    export CXX=${clang}/bin/clang++
    ./scripts/port.sh gt4 ${lib.escapeShellArg (toString image)} --native-only
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/share/gt4recomp"
    install -m755 build/native-gt4/ps2run "$out/bin/ps2run"
    install -m644 games/gt4/core.elf "$out/share/gt4recomp/core.elf"
    ln -s ${image} "$out/share/gt4recomp/disc.iso"
    cat > "$out/bin/gt4recomp" <<EOF_SCRIPT
    #!${stdenv.shell}
    set -eu
    export LD_LIBRARY_PATH="${
      lib.makeLibraryPath [ vulkan-loader ]
    }''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    data_home="''${XDG_DATA_HOME:-$HOME/.local/share}"
    mkdir -p "$data_home/gt4recomp"
    exec "$out/bin/ps2run" "$out/share/gt4recomp/core.elf" \\
      --disc "$out/share/gt4recomp/disc.iso" \\
      --memcard "$data_home/gt4recomp/gt4.ps2" --window "$@"
    EOF_SCRIPT
    chmod 755 "$out/bin/gt4recomp"
    runHook postInstall
  '';

  passthru = { inherit image; };

  meta = {
    description = "Statically recompiled native Linux build of Gran Turismo 4";
    longDescription = ''
      Builds Gran Turismo 4 from the selected PS2 disc image during the Nix
      build using ps2-web-recomp. The default image is supplied by the gt4
      package; use the image argument to select another ISO. The package
      includes game-derived code and data and is unfree.
    '';
    homepage = "https://github.com/snuri00/ps2-web-recomp";
    license = lib.licenses.unfree;
    mainProgram = "gt4recomp";
    platforms = [ "x86_64-linux" ];
  };
}
