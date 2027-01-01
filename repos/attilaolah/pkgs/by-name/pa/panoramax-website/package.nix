{
  fetchPnpmDeps,
  lib,
  makeWrapper,
  nodejs_24,
  pnpm_10,
  pnpmConfigHook,
  source,
  stdenv,
}: let
  inherit (source) version src;
in
  stdenv.mkDerivation {
    pname = "panoramax-website";
    inherit version src;

    patches = [
      ./website-header-offline-tests.patch
      ./website-same-origin-api.patch
    ];

    # Vite embeds these settings in the browser bundle at build time. Override
    # env via overrideAttrs to use a different API, map style or site metadata.
    env = {
      VITE_API_URL = "/";
      VITE_TITLE = "Panoramax";
      VITE_META_TITLE = "Panoramax";
      VITE_META_DESCRIPTION = "Panoramax is a collaborative platform for capturing and sharing street-level imagery.";
    };

    pnpmDeps = fetchPnpmDeps {
      pname = "panoramax-website";
      inherit version src;
      pnpm = pnpm_10;
      fetcherVersion = 4;
      hash = "sha256-PHWnb9ETxi23ixWGb2zAOXUk72rkq5nzTs8kB0JFyWs=";
    };

    nativeBuildInputs = [
      makeWrapper
      nodejs_24
      pnpmConfigHook
      pnpm_10
    ];

    doCheck = true;

    buildPhase = ''
      runHook preBuild
      pnpm build
      runHook postBuild
    '';

    checkPhase = ''
      runHook preCheck
      pnpm test:unit
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib/panoramax-website $out/bin
      cp -r admin app dist server.js package.json node_modules $out/lib/panoramax-website/
      makeWrapper ${nodejs_24}/bin/node $out/bin/panoramax-website         --add-flags "$out/lib/panoramax-website/server.js"
      runHook postInstall
    '';

    meta = {
      description = "Panoramax website";
      homepage = "https://gitlab.com/panoramax/server/website";
      license = lib.licenses.mit;
      mainProgram = "panoramax-website";
      maintainers = with lib.maintainers; [attila];
      sourceProvenance = [lib.sourceTypes.fromSource];
    };
  }
