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
  version = "0.1.5-unstable-2026-12-17";

  src = fetchFromGitHub {
    owner = "847850277";
    repo = "postman-gpui";
    rev = "4e5c61ee123811873080afd33787cb7c5c87404f";
    hash = "sha256-WDcqmZ+Mv8AeY1Ld2BlPnJOM0Z4kOeScmgX7zFHz0uI=";
  };

  cargoHash = "sha256-qgcr91GZ86oy0gB9l2nngtcwkymbhE+nsEC3wc61W3k=";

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
