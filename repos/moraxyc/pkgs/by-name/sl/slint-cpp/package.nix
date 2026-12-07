{
  lib,
  stdenv,
  sources,
  source ? sources.slint-cpp,

  cmake,
  corrosion,
  rustPlatform,
  cargo,
  rustc,
  rust-jemalloc-sys,
  pkg-config,
  fixDarwinDylibNames,
  fontconfig,
  freetype,
  libxkbcommon,
  wayland,
  libGL,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "slint-cpp";
  inherit (source) version src;

  __structuredAttrs = true;
  strictDeps = true;

  cargoPatches = [ ];
  patches = finalAttrs.cargoPatches;

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) pname version src;
    patches = finalAttrs.cargoPatches;
    hash = finalAttrs.passthru.cargoHash;
  };

  cmakeDir = "../api/cpp";

  cmakeFlags = [
    (lib.cmakeBool "SLINT_BUILD_TESTING" false)
    (lib.cmakeBool "SLINT_BUILD_EXAMPLES" false)
    (lib.cmakeBool "SLINT_FEATURE_INTERPRETER" false)
    (lib.cmakeBool "SLINT_FEATURE_LIVE_PREVIEW" false)
    (lib.cmakeBool "SLINT_FEATURE_TESTING" false)
    (lib.cmakeBool "SLINT_FEATURE_SYSTEM_TESTING" false)
    (lib.cmakeBool "SLINT_FEATURE_MCP" false)
    (lib.cmakeBool "SLINT_FEATURE_BACKEND_QT" false)
    (lib.cmakeBool "SLINT_FEATURE_RENDERER_SKIA" false)
    (lib.cmakeBool "SLINT_FEATURE_RENDERER_SKIA_OPENGL" false)
    (lib.cmakeBool "SLINT_FEATURE_RENDERER_SKIA_VULKAN" false)
    (lib.cmakeBool "SLINT_FEATURE_RENDERER_FEMTOVG" true)
    (lib.cmakeBool "SLINT_FEATURE_RENDERER_FEMTOVG_WGPU" false)
    (lib.cmakeBool "SLINT_FEATURE_RENDERER_SOFTWARE" true)
    (lib.cmakeFeature "SLINT_STYLE" "fluent")
    (lib.cmakeBool "BUILD_SHARED_LIBS" true)
  ];

  nativeBuildInputs = [
    cmake
    rustPlatform.cargoSetupHook
    cargo
    rustc
    pkg-config
  ]
  # Cargo sets the dylib install name to its build directory
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ fixDarwinDylibNames ];

  buildInputs = [
    rust-jemalloc-sys
    corrosion
    fontconfig
    freetype
  ];

  # winit and glutin open these with dlopen()
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --add-rpath ${
      lib.makeLibraryPath [
        libGL
        libx11
        libxcursor
        libxi
        libxkbcommon
        libxrandr
        wayland
      ]
    } $out/lib/libslint_cpp.so
  '';

  passthru = {
    inherit (source) cargoHash;
    # fetchrix computes cargoHash for a new release
    fetchrix.withSource =
      { src, version, ... }:
      finalAttrs.finalPackage.overrideAttrs (prevAttrs: {
        inherit src version;
        passthru = prevAttrs.passthru // {
          cargoHash = lib.fakeHash;
        };
      });
  };

  meta = {
    description = "C++ API of the Slint declarative GUI toolkit";
    homepage = "https://slint.dev";
    changelog = "https://github.com/slint-ui/slint/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = with lib.licenses; [ gpl3Only ];
    maintainers = with lib.maintainers; [ moraxyc ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
