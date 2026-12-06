{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  clang,
  pipewire,
  libclang,
}:

rustPlatform.buildRustPackage (finallAttrs: {
  pname = "zarumet";
  version = "0-unstable-2026-12-05";

  # https://github.com/Immelancholy/Zarumet
  src = fetchFromGitHub {
    owner = "Immelancholy";
    repo = "Zarumet";
    rev = "7d2d8b6047aa31f42bb41131ca4dfc37f7248f0d";
    hash = "sha256-HBQQAMVBSa65YaEDC498O3ZGrnbIQQatoJgCAm8qMvg=";
  };

  cargoHash = "sha256-WsLLgWPT71Q4YQQAG5HQkeG1Ob6fvu41q/nIdoUlfDs=";

  nativeBuildInputs = [
    pkg-config
    clang
  ];

  buildInputs = [ pipewire ];

  LIBCLANG_PATH = "${libclang.lib}/lib";

  passthru.updateArgs = [ "--version=branch" ];

  meta = {
    description = "Zarumet is an mpd client for the terminal written in Rust";
    homepage = "https://github.com/Immelancholy/Zarumet";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ lonerOrz ];
    mainProgram = "zarumet";
    platforms = lib.platforms.linux;
  };
})
