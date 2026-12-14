{
  lib,
  bun,
  fetchFromGitHub,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  name = "saturn4-bridge";
  version = "0-unstable-2026-09-12";

  src = fetchFromGitHub {
    owner = "Bulrok";
    repo = "saturn4-bridge-linux";
    rev = "eb5fa36b48fcc56e86f89651e24fe4feb841165d";
    hash = "sha256-3yzvH/7cbkfN+doLKqs2VR55p7ZG/jZXBT1LZX2o8r4=";
  };

  buildInputs = [ bun ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 saturn4.js $out/bin/saturn4

    runHook postInstall
  '';

  # shebang will be fixed by patchShebang in fixupPhase

  __structuredAttrs = true;
  strictDeps = true;

  meta = {
    homepage = "https://github.com/Bulrok/saturn4-bridge-linux";
    mainProgram = "saturn4";
    license = lib.licenses.gpl3Plus;
  };
}
