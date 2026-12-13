{
  lib,
  stdenv,
  callPackage,
  fetchgit,
  fetchFromGitHub,
  fetchurl,
  makeWrapper,
  git,
  python3,
  clang,
  lld,
  llvm,
  ninja,
  gnumake,
  pkg-config,
  vulkan-headers,
  vulkan-loader,
  sdl3,
  shaderc,
  spirv-tools,
  vulkan-validation-layers,
  opus,
  libvpx,
  zstd,
  fetchtorrent-high-peer-limit,
  gameDump ? fetchtorrent-high-peer-limit {
    url = "magnet:?xt=urn:btih:8F4840CCB0784688B02DF6F9D8ACDBA88D03F96B";
    hash = "sha256-/Ehjo4NxWacdQ5D0A8Qwmqyo9c0WA8/Z/SnIZu5MJQU=";
  },
  baseNsp ? "${gameDump}/Ring Fit Adventure [01002FF008C24000][v0].nsp",
  updateNsp ? "${gameDump}/Ring Fit Adventure [01002FF008C24800][v327680].nsp",
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
  cpu ? "v3",
}:

let
  version = "0.1.0-unstable-2026-12-04";

  src = fetchgit {
    url = "https://iris.radicle.network/z4FRkA5XddnK9joFuV57c6Akua4po.git";
    rev = "9a87986404083d065ff8aa21a1aef69f18143ee7";
    hash = "sha256-n8WYSF0RDx0W6Yp93+pM23w0msMEgVSkenSky09q+Z8=";
  };

  hactoolSrc = fetchFromGitHub {
    owner = "SciresM";
    repo = "hactool";
    rev = "1d64a83450e025622f3468c28fc4164dad2c5ef6";
    hash = "sha256-PzZ1QAbgyXAjWQ0OEM1cbcojSUdfCLpEggxjWBe6vlY=";
  };

  vmaHeader = fetchurl {
    url = "https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/VulkanMemoryAllocator/v3.4.0/include/vk_mem_alloc.h";
    hash = "sha256-hIe3mVrTsmPrc7xbmnfXGqaba+9dWKcVwC0mY6/YHxo=";
  };

  buildPython = python3.withPackages (ps: [
    ps.cryptography
    ps.lz4
    ps.numpy
  ]);

  hactool = stdenv.mkDerivation {
    pname = "ring-fit-recomp-hactool";
    inherit src version;

    patches = [ ./rfa-nix.patch ];

    nativeBuildInputs = [
      git
      gnumake
      python3
    ];

    buildPhase = ''
      runHook preBuild
      cp -r ${hactoolSrc} hactool-src
      chmod -R u+w hactool-src
      python3 tools/build_hactool.py --no-fetch --src "$PWD/hactool-src" --out "$PWD/hactool-out"
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 hactool-out/hactool "$out/bin/hactool"
      install -Dm644 hactool-out/LICENSE "$out/share/licenses/hactool/LICENSE"
      runHook postInstall
    '';
  };

  xlate = callPackage ./xlate.nix {
    inherit src version;
  };

  runtimeDeps = [
    sdl3
    opus
    libvpx
    zstd
    vulkan-loader
    shaderc
    spirv-tools
    vulkan-validation-layers
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "ring-fit-recomp";
  inherit src version;

  patches = [ ./rfa-nix.patch ];

  hardeningDisable = [ "all" ];

  nativeBuildInputs = [
    makeWrapper
    buildPython
    clang
    lld
    llvm
    ninja
    pkg-config
  ];

  buildInputs = [
    vulkan-headers
  ]
  ++ runtimeDeps;

  # Upstream build_game.py links -l:libstdc++.a on Linux; expose GCC's static libstdc++.
  NIX_LDFLAGS = "-L${stdenv.cc.cc}/lib";

  buildPhase = ''
    runHook preBuild

    mkdir -p toolchain/vma
    cp ${vmaHeader} toolchain/vma/vk_mem_alloc.h

    keys_file="${keys}"
    if [ -d "$keys_file" ]; then
      keys_file="$keys_file/prod.keys"
    fi

    ${buildPython}/bin/python3 tools/extract.py \
      --hactool "${hactool}/bin/hactool" \
      --base "${baseNsp}" \
      --update "${updateNsp}" \
      --keys "$keys_file" \
      --work "$PWD/build" || {
      for log in build/logs/*.log; do
        [ -f "$log" ] && echo "=== $log ===" && cat "$log"
      done
      exit 1
    }

    ${buildPython}/bin/python3 recomp/gen.py \
      --exefs build/extracted/v120/exefs \
      --out generated/rfa120 \
      --patches recomp/patches-rfa120.txt \
      --jobs "$NIX_BUILD_CORES"

    ${buildPython}/bin/python3 tools/build_game.py \
      --version rfa120 \
      --cpu "${cpu}" \
      --exefs build/extracted/v120/exefs \
      --romfs build/extracted/v120/romfs \
      --jobs "$NIX_BUILD_CORES"

    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    LD_LIBRARY_PATH="${lib.makeLibraryPath (map lib.getLib runtimeDeps)}" \
      ./build/rfa120/ringfit --selftest
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    share="$out/share/ring-fit-recomp"
    mkdir -p "$share" "$out/bin"

    install -Dm755 build/rfa120/ringfit "$share/ringfit"
    patchelf --add-rpath "${lib.makeLibraryPath (map lib.getLib runtimeDeps)}" "$share/ringfit"
    install -Dm644 build/rfa120/romfs-index.bin "$share/romfs-index.bin"
    install -Dm644 ringfit.ini.example "$share/ringfit.ini.example"
    cp -r build/extracted/v120/exefs "$share/exefs"
    cp -r build/extracted/v120/romfs "$share/romfs"
    ln -s "${xlate}/bin/ringfit_xlate" "$share/ringfit_xlate"
    ln -s "${xlate}/bin/ringfit_xlate.id" "$share/ringfit_xlate.id"

    cat > "$out/bin/ring-fit-recomp" <<'SCRIPT'
    #!/bin/sh
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/ring-fit-recomp"
    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/ring-fit-recomp"
    config="''${XDG_CONFIG_HOME:-$HOME/.config}/ring-fit-recomp"
    mkdir -p "$data/profile" "$cache/shader-cache" "$config"
    export RFA_EXEFS="''${RFA_EXEFS:-${placeholder "out"}/share/ring-fit-recomp/exefs}"
    export RFA_ROMFS="''${RFA_ROMFS:-${placeholder "out"}/share/ring-fit-recomp/romfs}"
    export RFA_ROMFS_INDEX="''${RFA_ROMFS_INDEX:-${placeholder "out"}/share/ring-fit-recomp/romfs-index.bin}"
    export RFA_XLATE="''${RFA_XLATE:-${placeholder "out"}/share/ring-fit-recomp/ringfit_xlate}"
    export RFA_PROFILE_DIR="''${RFA_PROFILE_DIR:-$data/profile}"
    export RFA_SHADER_CACHE="''${RFA_SHADER_CACHE:-$cache/shader-cache}"
    export RFA_PIPELINE_CACHE="''${RFA_PIPELINE_CACHE:-$cache/pipeline-cache.bin}"
    export RFA_INI="''${RFA_INI:-$config/ringfit.ini}"
    exec "${placeholder "out"}/share/ring-fit-recomp/ringfit" "$@"
    SCRIPT
    chmod +x "$out/bin/ring-fit-recomp"

    wrapProgram "$out/bin/ring-fit-recomp" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath (map lib.getLib runtimeDeps)}

    ln -s ring-fit-recomp "$out/bin/ring-fit-recomp-play"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$(mktemp -d)" "$out/bin/ring-fit-recomp" --selftest
    runHook postInstallCheck
  '';

  passthru = {
    inherit hactool xlate;
  };

  meta = {
    description = "Static recompilation of Ring Fit Adventure (1.2.0) for Linux";
    homepage = "https://radicle.network/nodes/iris.radicle.network/rad%3Az4FRkA5XddnK9joFuV57c6Akua4po";
    license = lib.licenses.mit;
    mainProgram = "ring-fit-recomp";
    platforms = [ "x86_64-linux" ];
  };
})
