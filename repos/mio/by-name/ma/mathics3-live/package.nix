{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation {
  pname = "mathics3-live";
  version = "0-unstable-2026-12-26";

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-live";
    rev = "a3df6e323332079905dbf95229a3eaf187dc7a98";
    hash = "sha256-ZuTyLSiObvdMpTpTxINUytvV4hkXLe9RPWwx4qlH2xM=";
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
