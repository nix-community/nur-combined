{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation (finalAttrs: rec {
  name = "rime-kaomoji";

  src = fetchFromGitHub {
    owner = "rimeinn";
    repo = "rime-kaomoji";
    rev = "94426b5476ae066a9efa8853823797eb2666e00f";
    hash = "sha256-GUozGhjCBtWNdrdnoVCoqvqM04d/YAYoGJcXYKcZIrs=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm0644 kaomoji_suggestion.yaml -t $out/share/rime-data
    install -Dm0644 opencc/* -t $out/share/rime-data/opencc
    runHook postInstall
  '';

  meta = with lib; {
    homepage = "https://github.com/rimeinn/rime-kaomoji";
    description = "Kaomoji support for rime";
    license = licenses.lgpl3;
    maintainers = with maintainers; [ Freed-Wu ];
    platforms = platforms.unix;
  };
})
