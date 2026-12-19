# OpenTimelineIO, pinned to the commit Blender's build_environment uses.
# Blender's own patches are applied so the shared library is usable as a
# normal system dependency.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  imath,
  minizip-ng,
  rapidjson,
  zlib,
  # Blender source tree, used for the matching OTIO patches.
  blenderSrc,
}:

let
  info = (lib.importJSON ./deps-info.json).otio;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "opentimelineio";
  version = info.version;

  src = fetchFromGitHub {
    owner = "AcademySoftwareFoundation";
    repo = "OpenTimelineIO";
    rev = info.rev;
    hash = info.hash;
  };

  patches = [
    "${blenderSrc}/build_files/build_environment/patches/opentimelineio.diff"
    "${blenderSrc}/build_files/build_environment/patches/opentimelineio_shared.diff"
  ];

  postPatch = ''
    # nixpkgs installs minizip-ng-config.cmake; the patch renames the lookup
    # to plain "minizip" for Blender's bundled build.
    substituteInPlace CMakeLists.txt \
      --replace-fail 'find_package(minizip-ng CONFIG REQUIRED NAMES minizip)' \
      'find_package(minizip-ng CONFIG REQUIRED)'

    # nixpkgs' CMake target is MINIZIP::minizip-ng, while the patch expects
    # Blender's bundled target name.
    substituteInPlace src/opentimelineio/CMakeLists.txt \
      --replace-fail 'PRIVATE MINIZIP::minizip)' 'PRIVATE MINIZIP::minizip-ng)'
  '';

  nativeBuildInputs = [ cmake ];
  buildInputs = [
    imath
    minizip-ng
    rapidjson
    zlib
  ];

  cmakeFlags = [
    (lib.cmakeBool "OTIO_SHARED_LIBS" true)
    (lib.cmakeBool "OTIO_AUTOMATIC_SUBMODULES" false)
    (lib.cmakeBool "BUILD_TESTING" false)

    (lib.cmakeBool "OTIO_CXX_INSTALL" true)
    (lib.cmakeBool "OTIO_PYTHON_INSTALL" false)
    (lib.cmakeBool "OTIO_INSTALL_PYTHON_MODULES" false)
    (lib.cmakeBool "OTIO_DEPENDENCIES_INSTALL" false)

    (lib.cmakeBool "OTIO_FIND_PYBIND11" false)
    (lib.cmakeBool "OTIO_FIND_IMATH" true)
    (lib.cmakeBool "OTIO_FIND_RAPIDJSON" true)
    (lib.cmakeBool "OTIO_FIND_MINIZIP_NG" true)

    # The pinned main snapshot does not build with C++20 yet.
    (lib.cmakeFeature "CMAKE_CXX_STANDARD" "17")
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    # CMake may inherit an x86_64 host default from the builder; pin the
    # target so the dylib matches the rest of the Darwin closure.
    (lib.cmakeFeature "CMAKE_OSX_ARCHITECTURES" stdenv.hostPlatform.darwinArch)
    (lib.cmakeFeature "CMAKE_OSX_DEPLOYMENT_TARGET" stdenv.hostPlatform.darwinMinVersion)
  ];

  meta = {
    description = "Open Source API and interchange format for editorial timeline information";
    homepage = "https://github.com/AcademySoftwareFoundation/OpenTimelineIO";
    license = lib.licenses.asl20;
    platforms = lib.platforms.unix;
  };
})
