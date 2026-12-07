{
  cmake,
  corrosion,
  cargo,
  fetchFromGitHub,
  fontconfig,
  lib,
  libGL,
  libx11,
  libxcursor,
  libxi,
  libxkbcommon,
  ninja,
  patchelf,
  pkg-config,
  rustPlatform,
  rustc,
  stdenv,
  wayland,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "slint";
  version = "1.19.1";

  src = fetchFromGitHub {
    owner = "slint-ui";
    repo = "slint";
    rev = "v${finalAttrs.version}";
    hash = "sha256-HmJDDkG3PN2/vr4ws0751jDyC3gIuzSXE7AD7+l0s9M=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) pname version src;
    hash = "sha256-OIrdheq78tFsQkmGKIL19BXzcaXR+c5+Ht+NtaweA0Y=";
  };

  cmakeDir = "../api/cpp";

  nativeBuildInputs = [
    cmake
    corrosion
    cargo
    ninja
    pkg-config
    rustPlatform.cargoSetupHook
    rustc
  ]
  ++ lib.optional stdenv.hostPlatform.isLinux patchelf;

  buildInputs = [
    fontconfig
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    libGL
    libx11
    libxcursor
    libxi
    libxkbcommon
    wayland
  ];

  cmakeFlags = [
    "-DCMAKE_INSTALL_BINDIR=bin"
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
    "-DSLINT_FEATURE_BACKEND_QT=OFF"
    "-DSLINT_FEATURE_INTERPRETER=OFF"
    "-DSLINT_FEATURE_LIVE_PREVIEW=OFF"
    "-DSLINT_FEATURE_MCP=ON"
    "-DSLINT_FEATURE_SYSTEM_TESTING=ON"
  ];

  # The generic Cargo setup hook intentionally points tikv-jemalloc-sys at a
  # nonexistent sentinel. Slint builds it from its vendored source instead.
  postConfigure = ''
    unset JEMALLOC_OVERRIDE
  '';

  # Corrosion forwards GNU Make's jobserver flags to Cargo. Slint's bundled
  # compiler builds jemalloc, whose generated Makefile rejects those flags.
  cmakeGenerator = "Ninja";

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --add-rpath ${
      lib.makeLibraryPath [
        libGL
        libx11
        libxcursor
        libxi
        libxkbcommon
        wayland
      ]
    } $out/lib/libslint_cpp.so
  '';

  meta = {
    description = "Declarative GUI toolkit for C++ applications";
    homepage = "https://slint.dev";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
