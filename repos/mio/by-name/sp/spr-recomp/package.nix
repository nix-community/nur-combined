{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
  makeWrapper,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "spr-recomp";
  version = "0-unstable-2026-12-03";

  src = fetchFromGitHub {
    owner = "Elie-0066";
    repo = "SPR-Recomp-Project";
    rev = "66533766049bfafeedf86b5f78abf9f9e9e6dc98";
    hash = "sha256-89yiD8ZWt7BuVT3agvSdy4Tn4bI3i4kbsDhVrBvv4sM=";
  };

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/spr-recomp $out/bin
    cp -R . $out/share/spr-recomp/source

    cat > $out/bin/spr-recomp <<'SH'
    #!/bin/sh
    set -eu
    if [ "$#" -eq 0 ]; then
      PYTHONPATH=${placeholder "out"}/share/spr-recomp/source exec ${python3}/bin/python3 -m installer --help
    fi
    PYTHONPATH=${placeholder "out"}/share/spr-recomp/source exec ${python3}/bin/python3 -m installer "$@"
    SH
    chmod +x $out/bin/spr-recomp

    runHook postInstall
  '';

  meta = {
    description = "Build Splatoon Raiders Recomp from a user-provided game dump";
    homepage = "https://github.com/Elie-0066/SPR-Recomp-Project";
    license = lib.licenses.mit;
    mainProgram = "spr-recomp";
    platforms = lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
