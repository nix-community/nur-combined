{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
  makeWrapper,
}:

let
  python = python3.withPackages (ps: [
    ps.lz4
    ps.numpy
    ps.capstone
    ps.unicorn
    ps.zstandard
    ps.fonttools
    ps.pillow
    ps.archspec
  ]);
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "inhale";
  version = "0.8.2";

  src = fetchFromGitHub {
    owner = "mario-ttide";
    repo = "Inhale";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7Z83j201wr7rjFYmvhiJrSKjwWXlJf7qclKY08mZTAU=";
  };

  nativeBuildInputs = [
    python
    makeWrapper
  ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild
    python -m compileall -q .
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/inhale $out/bin
    cp -R . $out/share/inhale/source
    makeWrapper ${python}/bin/python3 $out/bin/inhale \
      --add-flags "-I $out/share/inhale/source" \
      --set PYTHONPATH "$out/share/inhale/source"
    runHook postInstall
  '';

  meta = {
    description = "Tools to build Kirby and the Forgotten Land (Switch 2) natively on PC";
    homepage = "https://github.com/mario-ttide/Inhale";
    license = lib.licenses.gpl3Plus;
    mainProgram = "inhale";
    platforms = lib.platforms.linux;
  };
})
