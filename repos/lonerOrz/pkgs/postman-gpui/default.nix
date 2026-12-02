{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
  sqlite,
  libxcb,
  libxkbcommon,
  fontconfig,
  freetype,
  wayland,
  zlib,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "postman-gpui";
  version = "0.1.4-unstable-2026-12-01";

  src = fetchFromGitHub {
    owner = "847850277";
    repo = "postman-gpui";
    rev = "caa0457f196d4ba687871f6c71c5790af62ae5f9";
    hash = "sha256-KoTCbJHNQLpI3wk2ilhb2Cm6RYBI25Ba2iehVDJiSmY=";
  };

  cargoHash = "sha256-IfKDHSdaJSaq5Y/+wkMMS4WRMldr4mTodFMHM++3/rg=";

  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    libxcb
    libxkbcommon
    fontconfig
    freetype
    openssl
    sqlite
    zlib
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    wayland
  ];

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf \
      --add-rpath ${wayland}/lib \
      $out/bin/postman-gpui
  '';

  doCheck = false;

  passthru.updateArgs = [ "--version=branch" ];

  meta = {
    description = "Postman GPUI is a native, cross-platform HTTP client built with Rust and GPUI";
    homepage = "https://github.com/847850277/postman-gpui";
    license = lib.licenses.mit;
    mainProgram = "postman-gpui";
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
