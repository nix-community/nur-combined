{
  lib,
  ltspice,
  fetchurl,
  stdenvNoCC,

  # nativeBuildInputs
  cpio,
  makeBinaryWrapper,
  pbzx,
  xar,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  inherit (ltspice) pname;
  version = "26.2.1";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchurl {
    url = "https://web.archive.org/web/20261207033515if_/https://ltspice.analog.com/software/LTspice_26.pkg";
    hash = "sha256-WZzZ5QZhDJ9Ck9BqwqdXclfnEhl16n3C/Dym0FPkqA8=";
  };

  nativeBuildInputs = [
    cpio
    makeBinaryWrapper
    pbzx
    xar
  ];

  unpackPhase = ''
    runHook preUnpack

    xar -xf $src Package.pkg/Payload
    pbzx -n Package.pkg/Payload | cpio -i

    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/Applications
    cp -r Applications/LTspice.app $out/Applications

    makeWrapper $out/Applications/LTspice.app/Contents/MacOS/LTspice $out/bin/ltspice

    runHook postInstall
  '';

  meta = ltspice.meta // {
    maintainers = with lib.maintainers; [ prince213 ];
    platforms = lib.platforms.darwin;
  };
})
