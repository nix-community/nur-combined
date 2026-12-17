{
  fetchFromGitHub,
  unstableGitUpdater,
  stdenv,
  lib,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "route-chain";
  version = "1.1.0-unstable-2026-12-17";
  src = fetchFromGitHub {
    owner = "xddxdd";
    repo = "route-chain";
    rev = "b3e12ed6eb3be1f60b146a299bca62784ce6abbf";
    hash = "sha256-BFOA6C2YsXEz2pI3mSTktMHL1XSexwlOhJN9diu57uk=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  enableParallelBuilding = true;
  installPhase = ''
    runHook preInstall

    make install PREFIX=$out

    runHook postInstall
  '';

  passthru.updateScript = unstableGitUpdater {
    url = "https://github.com/xddxdd/route-chain";
    tagPrefix = "v";
  };
  meta = {
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Small app to generate a long path in traceroute";
    homepage = "https://github.com/xddxdd/route-chain";
    license = lib.licenses.unlicense;
    mainProgram = "route-chain";
  };
})
