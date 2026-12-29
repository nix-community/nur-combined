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
  version = "0.1.8-unstable-2026-12-28";

  src = fetchFromGitHub {
    owner = "847850277";
    repo = "postman-gpui";
    rev = "0a915f2501fbde42366646e1e205eb7773e045f0";
    hash = "sha256-68qxf8aO5u1/9Ql3Ok2ZakfSoBkkQuT2CSOtWHL9om8=";
  };

  cargoHash = "sha256-nhNS+PN/5P4G5ETVcxqWotohDgqxJkZJc87MnIKoysQ=";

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
