{
  lib,
  stdenv,
  fetchFromGitLab,
  clang,
  llvm,
  lld,
  ninja,
  python3,
  python3Packages,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  sdl3,
  libopus,
  libvpx,
  zstd,
  xxhash,
  git,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "kar-recomp";
  version = "0.2.10";

  src = fetchFromGitLab {
    domain = "gitlab.com";
    owner = "gooner-team";
    repo = "kar-recomp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-SVCmTEtHp3+yhN7hbugRddu5T6WwbRop24RSS2UNAWc=";
  };

  nativeBuildInputs = [
    clang
    llvm
    lld
    ninja
    python3
    python3Packages.fonttools
    python3Packages.lz4
    python3Packages.numpy
    git
  ];

  buildInputs = [
    vulkan-headers
    vulkan-loader
    vulkan-memory-allocator
    sdl3
    libopus
    libvpx
    zstd
    xxhash
  ];

  # The build script looks for vk_mem_alloc.h under scratchpad/vma/.
  postPatch = ''
    mkdir -p scratchpad/vma
    cp ${vulkan-memory-allocator}/include/vk_mem_alloc.h scratchpad/vma/
  '';

  env = {
    KAR_PORT_VERSION = finalAttrs.version;
    C_INCLUDE_PATH = lib.makeSearchPath "include" [
      vulkan-headers
      sdl3.dev
      libopus.dev
      libvpx.dev
      zstd.dev
      xxhash
    ];
    CPLUS_INCLUDE_PATH = lib.makeSearchPath "include" [
      vulkan-headers
      sdl3.dev
      libopus.dev
      libvpx.dev
      zstd.dev
      xxhash
    ];
    LIBRARY_PATH = lib.makeLibraryPath [
      vulkan-loader
      sdl3
      libopus
      libvpx
      zstd
      xxhash
      stdenv.cc.cc
    ];
  };

  buildPhase = ''
    runHook preBuild
    python3 tools/build/build.py --dist --runtime-only
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 build/dist/linux/kar $out/bin/kar-recomp
    runHook postInstall
  '';

  meta = {
    description = "Runtime-only build of kar-recomp (Kirby Air Riders static recompilation)";
    homepage = "https://gitlab.com/gooner-team/kar-recomp";
    license = lib.licenses.mit;
    mainProgram = "kar-recomp";
    platforms = [ "x86_64-linux" ];
  };
})
