# The npm tarball is upstream's release build: one bun bundle that requires nothing beyond node built-ins.
{
  lib,
  stdenvNoCC,
  nodejs_24,
  source,
}:
stdenvNoCC.mkDerivation {
  pname = "cnb-cli";
  inherit (source) version src;

  buildInputs = [nodejs_24];

  dontBuild = true;
  preferLocalBuild = true;

  installPhase = ''
    runHook preInstall

    # No PATH injection: repo detection and login shell out to the user's own git and browser opener.
    install -Dm755 dist/index.js $out/bin/cnb

    install -Dm644 LICENSE.md README.md -t $out/share/doc/cnb-cli

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    $out/bin/cnb --version | grep -Fx '${source.version}'

    runHook postInstallCheck
  '';

  meta = {
    description = "CNB CLI is the command line tool of CNB platform OpenAPI";
    homepage = "https://docs.cnb.cool/zh/develops/cnb-cli.html";
    changelog = "https://cnb.cool/cnb/skills/cnb-skill/-/releases/tag/${source.version}";
    license = lib.licenses.mit;
    mainProgram = "cnb";
    maintainers = [
      {
        name = "mzwing";
      }
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
