{
  lib,
  buildPackages,
  fetchFromGitHub,
  stdenv,

  # passthru
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "ksh93";
  version = "1.0.10-unstable-2026-12-12";

  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "ksh93";
    repo = "ksh";
    rev = "b15d42d5d9e7b44786dba9e06eca373e4bac20c4";
    hash = "sha256-fdK4JQwoCvcrXz+XmzXG9GbNgJ6AuTd8k7Sw6LkWTOo=";
  };

  enableParallelBuilding = true;

  env = lib.optionalAttrs stdenv.buildPlatform.isLinux {
    STDCAT = lib.getExe' buildPackages.coreutils "cat";
    STDCHMOD = lib.getExe' buildPackages.coreutils "chmod";
    STDCP = lib.getExe' buildPackages.coreutils "cp";
  };

  buildPhase = ''
    runHook preBuild

    sh bin/package make ''${enableParallelBuilding:+-j$NIX_BUILD_CORES}

    runHook postBuild
  '';

  doCheck = !stdenv.buildPlatform.isLinux;

  # flaky
  preCheck = ''
    rm -f src/cmd/ksh93/tests/{basic,sigchld,signal}.sh
  '';

  checkPhase = ''
    runHook preCheck

    sh bin/package test

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    sh bin/package install $out

    runHook postInstall
  '';

  passthru = {
    shellPath = "/bin/ksh";
    updateScript = nix-update-script {
      extraArgs = [ "--version=branch=${finalAttrs.meta.branch}" ];
    };
  };

  meta = {
    description = "93u+m fork of the KornShell";
    branch = "1.0";
    homepage = "https://github.com/ksh93/ksh";
    downloadPage = "https://github.com/ksh93/ksh/releases";
    changelog = "https://github.com/ksh93/ksh/blob/${finalAttrs.meta.branch}/NEWS";
    license =
      with lib.licenses;
      AND [
        epl20
        epl10
        bsd3
      ];
    maintainers = with lib.maintainers; [ prince213 ];
    mainProgram = "ksh";
    platforms = lib.platforms.unix;
  };
})
