# https://github.com/NixOS/nixpkgs/pull/454489
{
  lib,
  fetchurl,
  qqmusic,
  stdenvNoCC,

  # nativeBuildInputs
  undmg,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  inherit (qqmusic) pname;
  version = "11.12.0.73289";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchurl rec {
    name = "QQMusicMac11.12.0Build01.dmg";
    url = "https://web.archive.org/web/20261219072728if_/https://dldir.y.qq.com/ecosfile/music_clntupate/mac/other/${name}?sign=1797665246-RbgFvxE9D8ff1wfs-0-645056ee538fcdbdee402590aaee88cd";
    hash = "sha256-wtTwYweuh+Ed4THUzxI7xyYcB0CE+UGwNtJu9p/hWPs=";
  };

  nativeBuildInputs = [ undmg ];

  sourceRoot = ".";

  installPhase = ''
    runHook preInstall

    mkdir -p $out/Applications
    cp -r QQMusic.app $out/Applications

    runHook postInstall
  '';

  meta = qqmusic.meta // {
    maintainers = with lib.maintainers; [ prince213 ];
    platforms = lib.platforms.darwin;
  };
})
