{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation {
  pname = "mathics-threejs-backend";
  version = "1.3.3";

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "mathics-threejs-backend";
    rev = "aa9e31d187368e778d8ea0ecca0c55ba3a611dbe";
    hash = "sha256-1ClTmDuFERgkr0G5UmY24xGtzMZjpHSvt+GX73KlNjw=";
  };

  dontBuild = true;
  installPhase = ''
    runHook preInstall
    install -Dm644 docs/build.js "$out/share/mathics-threejs-backend/build.js"
    runHook postInstall
  '';

  meta = {
    description = "Three.js renderer for Mathics3 graphics";
    homepage = "https://github.com/Mathics3/mathics-threejs-backend";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.all;
  };
}
