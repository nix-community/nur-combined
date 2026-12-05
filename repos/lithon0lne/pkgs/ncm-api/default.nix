{
  lib,
  buildNpmPackage,
  fetchzip,
  nodejs,
  nix-update-script,
}:
buildNpmPackage rec {
  pname = "ncm-api";
  version = "4.41.1";
  src = fetchzip {
    url = "https://registry.npmjs.org/@neteasecloudmusicapienhanced/api/-/api-${version}.tgz";
    hash = "sha256-VP+w4YQxF5grDPeFMseYB86wq9hVcoPHhuYzzS0OMYQ=";
  };

  postPatch = ''
    ln -s ${./package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-LJG7MULGYPekLlC1Ct3GoSlfrZ2nfu4sY+SOtYJNzik=";

  buildInputs = [ nodejs ];

  dontNpmBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{bin,opt}
    cp -r package.json *.js */ $out/opt
    ln -s ../opt/app.js $out/bin/ncm-api

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Revival project for NeteaseCloudMusicApi Node.js Services";
    homepage = "https://github.com/NeteaseCloudMusicApiEnhanced/api-enhanced";
    mainProgram = "ncm-api";
    license = lib.licenses.mit;
    platforms = with lib.platforms; linux ++ darwin ++ windows;
  };
}
