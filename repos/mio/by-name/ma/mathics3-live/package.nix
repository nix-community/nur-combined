{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation {
  pname = "mathics3-live";
  version = "0-unstable-2026-10-08";

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-live";
    rev = "b2a4330be630bed82ea594602b6f6e1ee1f3e377";
    hash = "sha256-35NVpv0qZGB4prH+FVR5Af/+6MBwr4DxogC3/XLBoWs=";
  };

  dontBuild = true;
  installPhase = ''
    runHook preInstall
    install -d "$out/share/mathics3-live"
    cp -R content img repl overrides.json index.html requirements.txt "$out/share/mathics3-live/"
    runHook postInstall
  '';

  meta = {
    description = "Source assets for the Mathics3 Live JupyterLite frontend";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-live";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.all;
  };
}
