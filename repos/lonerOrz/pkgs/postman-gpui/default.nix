{
  lib,
  stdenv,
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
  rust-bin,
  makeRustPlatform,
}:

let
  rustToolchain = rust-bin.stable.latest.default;
  rustPlatform = makeRustPlatform {
    cargo = rustToolchain;
    rustc = rustToolchain;
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "postman-gpui";
  version = "0.1.8-unstable-2027-01-01";

  src = fetchFromGitHub {
    owner = "847850277";
    repo = "postman-gpui";
    rev = "1bd77978945cb4de33c0c49f1721dc43726ff5d8";
    hash = "sha256-FPDTKu/qadzdEpWYMTekRhR+r2HpLmuD7BVXf8a2+sg=";
  };

  cargoHash = "sha256-IcMva4j8cXYMO1qhep7nDpzNNwTXvjsjTXT3H2VSeJo=";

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
