{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  nasm,
  python3,
  git,
  openssl,
  aws-lc,
  zlib,
  zstd,
  dbus,
  libxkbcommon,
  wayland,
  libGL,
  makeWrapper,
  yt-dlp,
  ffmpeg,
  gallery-dl,
  p7zip,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "misterdownloadmanager";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "anefzaoui";
    repo = "misterdownloadmanager";
    tag = "v${finalAttrs.version}";
    hash = "sha256-1IlejZLbuZl7woP4ATbPGfSyoLk2Ql4go/+SsKwZtUw=";
  };

  cargoHash = "sha256-3ptVHnK93rNJ3J+PPmBj7/9W/rELq/maHTuyu/vCo4w=";

  nativeBuildInputs = [
    pkg-config
    cmake
    nasm
    python3
    makeWrapper
    rustPlatform.bindgenHook
    git
  ];

  buildInputs = [
    openssl
    aws-lc
    zlib
    zstd
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    dbus
    libxkbcommon
    wayland
    libGL
  ];

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    for bin in $out/bin/*; do
      wrapProgram "$bin" \
        --prefix LD_LIBRARY_PATH : ${
          lib.makeLibraryPath [
            libxkbcommon
            wayland
            libGL
          ]
        } \
        --prefix PATH : ${
          lib.makeBinPath [
            yt-dlp
            ffmpeg
            gallery-dl
            p7zip
          ]
        }
    done
  '';

  doCheck = false;

  meta = {
    description = "The ultimate open-source, clean-room download manager written from scratch in pure Rust";
    homepage = "https://github.com/anefzaoui/misterdownloadmanager";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "mdm-app";
  };
})
