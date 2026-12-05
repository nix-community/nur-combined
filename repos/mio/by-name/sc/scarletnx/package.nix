{
  lib,
  llvmPackages_23,
  fetchFromGitHub,
  fetchurl,
  linkFarm,
  cmake,
  ninja,
  meson,
  nasm,
  perl,
  python3,
  pkg-config,
  glslang,
  spirv-tools,
  patchelf,
  sdl3,
  vulkan-loader,
  writeShellApplication,
  coreutils,
  git,
  jq,
  nix,
  nixfmt,
}:
let
  rev = "e6ab9ea239be4070a7871ece3c77d02e238c6ca5";
  version = "0-unstable-2026-12-04";
  src = fetchFromGitHub {
    owner = "scarletnx";
    repo = "ScarletNX";
    inherit rev;
    hash = "sha256-k6ccyXlZvYcTHg7rPdI6lZCvQAMqzSrd/i1fF/YhdlE=";
  };
  deps = lib.mapAttrs (_: fetchurl) (lib.importJSON ./deps.json);
  # CPMUtil identifies downloads by the SHA-512 from the upstream manifest.
  archives = linkFarm "scarletnx-cpm-downloads" (
    lib.mapAttrsToList (_: dep: {
      name = builtins.convertHash {
        hash = dep.outputHash;
        hashAlgo = "sha512";
        toHashFormat = "base16";
      };
      path = dep;
    }) deps
  );
in
llvmPackages_23.stdenv.mkDerivation {
  pname = "scarletnx";
  inherit version src;

  nativeBuildInputs = [
    cmake
    ninja
    meson
    nasm
    perl
    python3
    pkg-config
    patchelf
  ];

  buildInputs = [ sdl3 ];

  postPatch = ''
    substituteInPlace cmake/cpmutil/CPMUtil.cmake \
      --replace-fail 'file(DOWNLOAD ''${url} ''${file}' \
                     'file(DOWNLOAD file://${archives}/''${hash} ''${file}'
    # Source archives omit Git metadata. Stamp the pinned revision in builds.
    substituteInPlace cmake/commit.cmake \
      --replace-fail 'file(CONFIGURE OUTPUT' 'set(branch "main")
    set(commit "${builtins.substring 0 7 rev}")
    set(date "${lib.removePrefix "0-unstable-" version}")
    file(CONFIGURE OUTPUT'
    patchShebangs scripts
  '';

  # Match upstream's -O2 preset. At -O3 Clang crashes on the generated ARM decoder.
  cmakeBuildType = "RelWithDebInfo";

  cmakeFlags = [
    "-DSNX_DEPLOY=OFF"
    "-DSNX_BUILD_TESTING=OFF"
    "-DBUILD_TESTING=OFF"
    "-DSNX_BUILD_ANDROID=OFF"
    "-DSNX_SYSTEM_SDL3=ON"
    "-DSNX_GLSLANG=${lib.getExe' glslang "glslang"}"
    "-DSNX_SPIRV_OPT=${lib.getExe' spirv-tools "spirv-opt"}"
    "-DSNX_SPIRV_VAL=${lib.getExe' spirv-tools "spirv-val"}"
  ];

  postFixup = ''
    # The driver symlinks dispatch by argv[0]. Keep them pointing at the ELF.
    patchelf --add-rpath "${lib.makeLibraryPath [ vulkan-loader ]}" "$out/bin/scarletnx"
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-scarletnx";
    runtimeInputs = [
      coreutils
      git
      jq
      nix
      nixfmt
      python3
    ];
    text = builtins.readFile ./update.sh;
  };

  meta = {
    description = "Static ARM64 recompiler with a Nintendo Switch runtime";
    homepage = "https://github.com/scarletnx/ScarletNX";
    license = lib.licenses.gpl3Plus;
    mainProgram = "scarletnx";
    platforms = [ "x86_64-linux" ];
  };
}
