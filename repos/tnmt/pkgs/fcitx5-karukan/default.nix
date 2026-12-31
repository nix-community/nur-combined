{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  rustPlatform,
  cargo,
  rustc,
  cmake,
  pkg-config,
  kdePackages,
  fcitx5,
  libxkbcommon,
  openssl,
  oniguruma,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "fcitx5-karukan";
  version = "0.1.0-unstable-2026-12-06";

  src = fetchFromGitHub {
    owner = "togatoga";
    repo = "karukan";
    rev = "9e98d966d2481d2aefe9910416ce78778462fca6";
    hash = "sha256-fZHr2hObJ2me73jcXFvBYaJLE4Kbu7wmahFBJMvs2Fg=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) pname version src;
    hash = "sha256-Wz/RO6wm9mjcyjPaUrFFXFj2DVqa1+D0qU04ih1xAMo=";
  };

  nativeBuildInputs = [
    rustPlatform.cargoSetupHook
    rustPlatform.bindgenHook
    cargo
    rustc
    cmake
    pkg-config
    kdePackages.extra-cmake-modules
  ];

  buildInputs = [
    fcitx5
    libxkbcommon
    openssl
    oniguruma
  ];

  dontWrapQtApps = true;
  cmakeDir = "../karukan-im/fcitx5/fcitx5-addon";
  cmakeFlags = [ (lib.cmakeBool "KARUKAN_NATIVE" false) ];

  env = {
    # target-cpu=native は再現性がないため使わない。llama.cpp の SIMD 有効化は
    # Rust の target feature に従うので、AVX2 を含む x86-64-v3 を指定する。
    RUSTFLAGS = lib.optionalString stdenv.hostPlatform.isx86_64 "-C target-cpu=x86-64-v3";
    KARUKAN_VERSION = finalAttrs.version;
  };

  # setup hook が AWS_LC_SYS_USE_SYSTEM=1 を設定して env を上書きするため、ここで戻す。
  # AWS-LC は入力にないのでソースからビルドさせる。
  preBuild = ''
    export AWS_LC_SYS_USE_SYSTEM=0
  '';

  # システム辞書はアドオンに同梱されず、利用側が ~/.local/share/karukan-im/dict.bin に置く。
  passthru.dictionary = fetchzip {
    url = "https://github.com/togatoga/karukan/releases/download/v0.1.0/dict.tgz";
    hash = "sha256-gWUZH3FQfuksslb/AqUvBU0OVFe9DMg0+8SpGHlASqA=";
    stripRoot = false;
  };

  meta = {
    description = "Neural kana-kanji input method addon for fcitx5";
    homepage = "https://github.com/togatoga/karukan";
    license = with lib.licenses; [
      mit
      asl20
    ];
    platforms = lib.platforms.linux;
    # Cargo.toml の rust-version が 1.92。
    broken = lib.versionOlder rustc.version "1.92";
  };
})
