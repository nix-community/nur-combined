{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  clang,
  lld,
  pkg-config,
  makeWrapper,
  sdl3,
  libGL,
  openal-soft,
  libarchive,
  unshield,
  nix-update-script,
  writeShellApplication,
}:

let
  rev = "60bd74325048634b91bbc0952599810513dd2ebc";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "reg2";
  version = "0.10.0";

  src = fetchFromGitHub {
    owner = "reG2-project";
    repo = "reG2";
    tag = "v${finalAttrs.version}";
    # The game's headers come from the pinned GTA2Hax submodule.
    fetchSubmodules = true;
    hash = "sha256-xuY2So87XwLsOsxjOGj7VQTmPT36s6zPEDcnDG/g2sI=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    clang
    lld
    pkg-config
    makeWrapper
  ];

  buildInputs = [
    sdl3
    libGL
    openal-soft
    libarchive
    unshield
  ];

  # Upstream's port has its own CMakeLists.txt; the root one is the MSVC 6 decomp build.
  cmakeDir = "../port";

  # Build only the game: the netcode's tests are not useful in a package.
  cmakeFlags = [
    "-GNinja"
    "-DCMAKE_BUILD_TYPE=RelWithDebInfo"
    "-DCMAKE_C_COMPILER=clang"
    "-DCMAKE_CXX_COMPILER=clang++"
    "-DCMAKE_EXE_LINKER_FLAGS=-fuse-ld=lld"
    "-DGTA2_VERSION=${finalAttrs.version}"
    "-DGTA2_COMMIT=${rev}"
    "-DGTA2_UPDATE_CHECK=OFF"
    "-DGTA2_OPENAL_DIR=${openal-soft}"
    "-DSDL3_DIR=${sdl3.dev}/lib/cmake/SDL3"
    "-DLibArchive_LIBRARY=${libarchive.lib}/lib/libarchive.so"
    "-DLibArchive_INCLUDE_DIR=${libarchive.dev}/include"
    "-DUNSHIELD_LIBRARY=${unshield}/lib/libunshield.so"
    "-DUNSHIELD_INCLUDE_DIR=${unshield}/include"
  ];

  # Only the game: the netcode's tests and the web target are not packaged.
  buildFlags = [ "gta2" ];

  doCheck = false;

  installPhase = ''
    runHook preInstall

    install -Dm755 reg2 $out/bin/reg2

    wrapProgram $out/bin/reg2 \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          stdenv.cc.cc.lib
          sdl3
          libGL
          openal-soft
          libarchive
          unshield
        ]
      }

    # The desktop file, AppStream metadata and icons upstream ships.
    ${finalAttrs.src}/port/packaging/linux/install_desktop.sh $out .

    runHook postInstall
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-reg2";
    text = ''
      export UPDATE_NIX_ATTR_PATH="reg2"
      exec ${lib.escapeShellArgs (nix-update-script { })} "$@"
    '';
  };

  meta = {
    description = "GTA2 rebuilt from its decompiled source, with modern graphics, controls and multiplayer";
    homepage = "https://github.com/reG2-project/reG2";
    license = lib.licenses.agpl3Plus;
    changelog = "https://github.com/reG2-project/reG2/releases/tag/v${finalAttrs.version}";
    mainProgram = "reg2";
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ ];
  };
})
