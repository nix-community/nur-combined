{
  lib,
  fetchFromGitHub,
  rustPlatform,
  makeWrapper,
  mpv,
  ffmpeg,
}:

rustPlatform.buildRustPackage {
  pname = "tiny-dlna";
  version = "0-unstable-2026-11-30";

  src = fetchFromGitHub {
    owner = "mitnk";
    repo = "tiny-dlna";
    rev = "c8cfb98b21e289e115ca8561ea9190ca4341024b";
    hash = "sha256-pBkjX6o9Q2O/BW/TD/zRPNHu4aAFivV2VKY/Hnw7r50=";
  };

  cargoHash = "sha256-kmLYnuFLFR4z6krbsuAKnEcQzVCCdw8OIa14JemcMGE=";

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    wrapProgram "$out/bin/tiny-render" \
      --prefix PATH : ${
        lib.makeBinPath [
          mpv
          ffmpeg
        ]
      }
  '';

  passthru.nixUpdateArgs = [ "--version=branch" ];

  meta = {
    description = "Tiny DLNA sender and receiver";
    homepage = "https://github.com/mitnk/tiny-dlna";
    license = lib.licenses.mit;
    mainProgram = "tiny-cli";
    platforms = lib.platforms.unix;
  };
}
