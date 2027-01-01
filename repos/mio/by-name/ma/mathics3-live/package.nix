{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
}:
stdenvNoCC.mkDerivation {
  pname = "mathics3-live";
  version = "0-unstable-2026-12-31";

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-live";
    rev = "27a3b6fe2a668e1db211dd2c063832c48dc0b186";
    hash = "sha256-fSm5iRZCR4Hj3XnrsqTmTOqeQbWPpkpgWyUuRSKP73c=";
  };

  dontBuild = true;
  installPhase = ''
    runHook preInstall
    install -d "$out/share/mathics3-live"
    cp -R content img repl overrides.json static-html requirements.txt "$out/share/mathics3-live/"
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Source assets for the Mathics3 Live JupyterLite frontend";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-live";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.all;
  };
}
