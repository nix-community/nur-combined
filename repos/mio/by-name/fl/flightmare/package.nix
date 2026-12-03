{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  python3,
  python3Packages,
  eigen,
  opencv4,
  yaml-cpp,
  zeromq,
  llvmPackages,
  writeShellApplication,
  git,
  nix,
  nixfmt,
}:
let
  zmqpp = stdenv.mkDerivation {
    pname = "zmqpp";
    version = "4.2.0";
    src = fetchFromGitHub {
      owner = "zeromq";
      repo = "zmqpp";
      rev = "f8ff127683dc555aa004c0e6e2b18d2354a375be";
      hash = "sha256-UZyJpBEOf/Ys+i2tiBTjv4PlM5fHjjNLWuGhpgcmYyM=";
    };
    nativeBuildInputs = [ cmake ];
    buildInputs = [ zeromq ];
    cmakeFlags = [
      "-DZMQPP_BUILD_TESTS=OFF"
      "-DZMQPP_BUILD_EXAMPLES=OFF"
      "-DZMQPP_BUILD_CLIENT=OFF"
      "-DZMQPP_BUILD_SHARED=ON"
      "-DZMQPP_BUILD_STATIC=OFF"
      "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    ];
    doCheck = false;
    meta.platforms = lib.platforms.darwin;
  };
  pybind11 = python3Packages.pybind11;
in
stdenv.mkDerivation {
  pname = "flightmare";
  version = "0-unstable-2024-12-07";

  src = fetchFromGitHub {
    owner = "AvidEslami";
    repo = "flightmare";
    rev = "2b33be9e0f966e0c74b3349f5e93ffa67229ec9e";
    hash = "sha256-UqPzMa+4VPb60ST+cA0vBH9Yb54tkdS1WIjVipAwHnk=";
  };

  patches = [ ./darwin-build.patch ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
    pybind11
  ];

  buildInputs = [
    eigen
    opencv4
    yaml-cpp
    zeromq
    zmqpp
    llvmPackages.openmp
  ];

  sourceRoot = "source/flightlib";
  cmakeFlags = [
    "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
    "-DBUILD_SHARED_LIBS=ON"
    "-DBUILD_TESTS=OFF"
    "-DBUILD_UNITY_BRIDGE_TESTS=OFF"
    "-DBUILD_BENCH=OFF"
    "-DENABLE_FAST=ON"
    "-DENABLE_PARALLEL=ON"
    "-DEIGEN_FROM_SYSTTEM=ON"
    "-DPYTHON_EXECUTABLE=${python3}/bin/python3"
    "-DCMAKE_LIBRARY_OUTPUT_DIRECTORY=${placeholder "out"}/${python3.sitePackages}"
  ];

  preConfigure = ''
    mkdir -p "$out/${python3.sitePackages}"
  '';

  installPhase = ''
    runHook preInstall
    install -d "$out/lib" "$out/include" "$out/share/flightmare/flightlib"
    ln -s "$out/${python3.sitePackages}/libflightlib.dylib" "$out/lib/libflightlib.dylib"
    cp -R "$src/flightlib/include/flightlib" "$out/include/"
    cp -R "$src/flightlib/configs" "$out/share/flightmare/flightlib/"
    runHook postInstall
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-flightmare";
    runtimeInputs = [
      git
      nix
      python3
      nixfmt
    ];
    text = ''
      exec python3 ${./update.py} "$@"
    '';
  };

  meta = {
    description = "Flexible modular quadrotor simulator physics library and Python bindings";
    homepage = "https://github.com/AvidEslami/flightmare";
    license = lib.licenses.mit;
    platforms = lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
