{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  zlib,
  cryptopp,
  fmt,
  nlohmann_json,
  capstone,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "shadpkg";
  version = "0-unstable-2026-12-09";

  src = fetchFromGitHub {
    owner = "seregonwar";
    repo = "ShadPKG";
    rev = "f294146cbe7cad375c4a28ce16885621b0e00288";
    hash = "sha256-jXDo97/ga60pGisIcduee8ptoNmYw2k3fyGOXCaAoZo=";
  };

  nativeBuildInputs = [
    cmake
    ninja
  ];
  buildInputs = [
    zlib
    cryptopp
    fmt
    nlohmann_json
    capstone
  ];

  patches = [ ./capstone-target-alias.patch ];

  cmakeFlags = [
    "-DBUILD_GUI=OFF"
  ]
  # The upstream CMake finds these through Conan-provided config files; point
  # it at the Nix packages instead.
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
  ];

  strictDeps = true;

  # Upstream defines no install rules.
  installPhase = ''
    runHook preInstall
    install -Dm755 shadpkg $out/bin/shadpkg
    runHook postInstall
  '';

  meta = {
    description = "Derive PKG encryption keys and extract content from PlayStation 4 PKG files";
    homepage = "https://github.com/seregonwar/ShadPKG";
    license = lib.licenses.mit;
    mainProgram = "shadpkg";
    platforms = lib.platforms.all;
  };
})
