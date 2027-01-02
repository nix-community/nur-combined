{
  lib,
  stdenv,
  fetchFromGitHub,
}:
stdenv.mkDerivation {
  pname = "padremin";
  version = "0.1.0-unstable-2027-01-02";

  src = fetchFromGitHub {
    owner = "lillycham";
    repo = "padremin";
    rev = "fe92fad9b7352cd1cb7fd209985cb2b4aad120ba";
    hash = "sha256-07vqSQJcdserlc/RyYqT4L1YFULBHndIQhOFL0dOqqM=";
  };

  buildPhase = ''
    runHook preBuild
    $CC -O2 -Wall -fobjc-arc padremin.c window.m -o padremin \
      -framework Cocoa -framework AudioToolbox -framework CoreMIDI
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    $CC -O1 -Wall test.c -o test \
      -framework ApplicationServices -framework AudioToolbox -framework CoreMIDI
    ./test
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 padremin $out/bin/padremin
    runHook postInstall
  '';

  meta = {
    description = "A theremin on a Mac trackpad";
    homepage = "https://github.com/lillycham/padremin";
    license = lib.licenses.mit;
    mainProgram = "padremin";
    platforms = lib.platforms.darwin;
  };
}
