{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
  makeWrapper,
  nix-update-script,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "spr-recomp";
  version = "0.3.0";

  src = fetchFromGitHub {
    owner = "Elie-0066";
    repo = "SPR-Recomp-Project";
    tag = "v${finalAttrs.version}";
    hash = "sha256-KCewvtq2nWtBS3khiH8I6xuypKJPgV9aPbggr60NdjQ=";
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

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Build Splatoon Raiders Recomp from a user-provided game dump";
    homepage = "https://github.com/Elie-0066/SPR-Recomp-Project";
    license = lib.licenses.mit;
    mainProgram = "spr-recomp";
    platforms = lib.platforms.darwin ++ lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
