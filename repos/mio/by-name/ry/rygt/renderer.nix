{
  lib,
  clangStdenv,
  cmake,
  ninja,
  pkg-config,
  python3,
  git,
  fetchFromGitHub,
  alsa-lib,
  boost,
  cli11,
  cryptopp,
  ffmpeg,
  fmt,
  freetype,
  half,
  httplib,
  jack2,
  libdecor,
  libpng,
  libpulseaudio,
  libunwind,
  libusb1,
  libx11,
  libxcb,
  libxcursor,
  libxext,
  libxi,
  libxrandr,
  libxscrnsaver,
  libxtst,
  libgbm,
  magic-enum,
  minimp3,
  miniupnpc,
  miniz,
  nlohmann_json,
  openal,
  pipewire,
  pugixml,
  rapidjson,
  renderdoc,
  robin-map,
  sdl3,
  sdl3-mixer,
  sndio,
  stb,
  toml11,
  udev,
  util-linux,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  xbyak,
  xorgproto,
  xxhash,
  zlib,
  zstd,
}:

# The GT7 renderer (shadGT, in the RyGT source's renderer/ directory) built for Linux as
# libSceVideoOut.prx. That library also exports the libSceGnmDriver NIDs, so the game's GNM calls
# reach the real Vulkan renderer instead of the runtime's placeholders.
#
# The build follows the shadPS4 recipe: Clang, the host's libraries (ENABLE_SYSTEM_LIBRARIES), and
# SHADGT_RYTY_GPU, which builds the emulator core as the .prx instead of a Windows executable.
let
  rendererCmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DENABLE_DISCORD_RPC=OFF"
    "-DENABLE_UPDATER=OFF"
    "-DENABLE_TESTS=OFF"
    "-DENABLE_SYSTEM_LIBRARIES=ON"
    "-DSHADGT_RYTY_GPU=ON"
  ];
in
clangStdenv.mkDerivation {
  pname = "rygt-renderer";
  version = "0-unstable-2026-12-09";

  # The same source as rygt (same revision and hash), so Nix fetches it once.
  src = fetchFromGitHub {
    owner = "RyGT-Team";
    repo = "RyGT";
    rev = "7bdccc5bfa90eefd93ad17c88651a3aa19367fa4";
    hash = "sha256-Wyn7nJa8GBxrPvv/oDvbEj2e3hOgpAdl1zxfrMwWqOk=";
    fetchSubmodules = true;
  };

  # Applies to the pinned revision (see RENDERER-LINUX.md).
  patches = [ ./patches/renderer-linux.patch ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
    git
  ];

  buildInputs = [
    alsa-lib
    boost
    cli11
    cryptopp
    ffmpeg
    fmt
    freetype
    half
    httplib
    jack2
    libdecor
    libgbm
    libpng
    libpulseaudio
    libunwind
    libusb1
    libx11
    libxcb
    libxcursor
    libxext
    libxi
    libxrandr
    libxscrnsaver
    libxtst
    magic-enum
    miniupnpc
    minimp3
    miniz
    nlohmann_json
    openal
    pipewire
    pugixml
    rapidjson
    renderdoc
    robin-map
    sdl3
    sdl3-mixer
    sndio
    stb
    toml11
    udev
    util-linux
    vulkan-headers
    vulkan-loader
    vulkan-memory-allocator
    xbyak
    xorgproto
    xxhash
    zlib
    zstd
  ];

  cmakeFlags = rendererCmakeFlags;

  # -fdeclspec/-fms-extensions: the sources use __declspec. Several enums have named values past
  # magic_enum's default range of 128.
  env.NIX_CFLAGS_COMPILE = lib.concatStringsSep " " [
    "-fdeclspec"
    "-fms-extensions"
    "-DMAGIC_ENUM_NO_AUTO_IS_FLAGS"
    "-DMAGIC_ENUM_RANGE_MIN=-1024"
    "-DMAGIC_ENUM_RANGE_MAX=4096"
    "-Wno-deprecated-declarations"
  ];

  # The renderer is its own CMake project inside the RyGT source tree, so the phases below run
  # CMake on renderer/ from the source root. The renderer and Audio3d are built from the upstream targets.
  dontUseCmakeConfigure = true;
  configurePhase = ''
    runHook preConfigure
    cmake -S renderer -B build -G Ninja ${lib.escapeShellArgs rendererCmakeFlags}
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    cmake --build build --target ryty_gpu ryty_audio3d --parallel "''${NIX_BUILD_CORES:-1}"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 build/libSceVideoOut.prx "$out/lib/rygt/libSceVideoOut.prx"
    install -Dm755 build/libSceAudio3d.prx "$out/lib/rygt/libSceAudio3d.prx"
    runHook postInstall
  '';

  # The library must export the GNM driver NIDs under their own names, because that is how the
  # runtime's loader finds them; sceGnmAddEqEvent (b0xyllnVY-I) is the call GT7 stops at when no
  # library provides it. It must also load: dlopen resolves every symbol at once, so a missing one
  # is a load failure here instead of a crash in the emulator.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export PATH="${lib.makeBinPath [ (clangStdenv.cc.bintools.bintools) ]}:$PATH"
    ${clangStdenv.cc.bintools.targetPrefix}nm -D --defined-only "$out/lib/rygt/libSceVideoOut.prx" | grep -q ' b0xyllnVY-I$'
    # Loading the library runs its static initializers, which make the user's configuration folder.
    export HOME="$TMPDIR/home"
    export XDG_DATA_HOME="$TMPDIR/home/.local/share"
    mkdir -p "$XDG_DATA_HOME"
    ${python3.interpreter} -c 'import ctypes, sys; ctypes.CDLL(sys.argv[1]); print("loads")' \
      "$out/lib/rygt/libSceVideoOut.prx"
    runHook postInstallCheck
  '';

  meta = {
    description = "GT7 renderer (shadGT) built for Linux as libSceVideoOut.prx";
    homepage = "https://github.com/RyGT-Team/RyGT";
    license = lib.licenses.gpl2Only;
    platforms = [ "x86_64-linux" ];
  };
}
