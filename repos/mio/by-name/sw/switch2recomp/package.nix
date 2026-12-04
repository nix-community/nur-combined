{
  lib,
  stdenv,
  fetchFromGitHub,
  python3,
  python3Packages,
  makeWrapper,
}:
stdenv.mkDerivation {
  pname = "switch2recomp";
  version = "0-unstable-2026-12-04";

  src = fetchFromGitHub {
    owner = "SwitchRECOMP-Dev";
    repo = "Switch2RECOMP";
    rev = "63e385b82edd2ecfb2963e983631fad7457ca9d9";
    hash = "sha256-7SxRBGub5WvPNpMVCGsNhILutSmQmFq4pERx++hlTBA=";
  };

  patches = [ ./darwin-support.patch ];

  nativeBuildInputs = [
    makeWrapper
    python3
  ];
  buildInputs = [
    python3Packages.capstone
    python3Packages.lz4
  ];

  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    if [ "${if stdenv.hostPlatform.isDarwin then "1" else "0"}" = 1 ]; then
      python3 switchrecomp.py --build-runtime --target macos --backend headless --cc "$CC"
    fi
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/switch2recomp" "$out/bin"
    cp -R . "$out/share/switch2recomp/"
    makeWrapper ${python3}/bin/python3 "$out/bin/switch2recomp" \
      --add-flags "$out/share/switch2recomp/switchrecomp.py"
    runHook postInstall
  '';

  meta = {
    description = "Static Nintendo Switch game recompiler";
    homepage = "https://github.com/SwitchRECOMP-Dev/Switch2RECOMP";
    license = lib.licenses.agpl3Plus;
    mainProgram = "switch2recomp";
    platforms = lib.platforms.darwin;
  };
}
