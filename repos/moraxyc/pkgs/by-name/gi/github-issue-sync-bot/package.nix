{
  lib,
  stdenvNoCC,
  fetchPnpmDeps,
  makeWrapper,
  nodejs,
  nodejs-slim,
  pnpmConfigHook,
  pnpm_11,

  sources,
  source ? sources.github-issue-sync-bot,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  inherit (source) pname version src;
  patches = [
    # Upstream Config schema uses Schema.object for optional llm, which defaults to {} and fails required checks.
    ./optional-llm-schema.patch
  ];
  __structuredAttrs = true;
  strictDeps = true;

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs)
      pname
      version
      src
      pnpmInstallFlags
      ;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    hash = source.pnpmDepsHash;
  };
  pnpmInstallFlags = [
    "--prod"
    "--no-optional"
  ];

  dontPatchShebangs = true;
  dontBuild = true;

  nativeBuildInputs = [
    makeWrapper
    nodejs
    pnpm_11
    pnpmConfigHook
  ];

  doCheck = true;
  checkPhase = ''
    runHook preCheck

    ${lib.getExe nodejs-slim} --test test/*.test.ts

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/${finalAttrs.pname}" "$out/bin"
    cp -r package.json src node_modules "$out/lib/${finalAttrs.pname}/"
    find "$out/lib/${finalAttrs.pname}/node_modules" -name .bin -type d -exec rm -rf {} +
    rm -f \
      "$out/lib/${finalAttrs.pname}/node_modules/.modules.yaml" \
      "$out/lib/${finalAttrs.pname}/node_modules/.pnpm/lock.yaml"
    grep -rlI '^#!/nix/store/' "$out/lib/${finalAttrs.pname}" \
      | xargs -r sed -i '1s|^#!/nix/store/[^/]*/bin/node$|#!/usr/bin/env node|'

    install -Dm644 config.example.json "$out/share/doc/${finalAttrs.pname}/config.example.json"

    makeWrapper ${lib.getExe nodejs-slim} "$out/bin/github-issue-sync-bot" \
      --add-flags "$out/lib/${finalAttrs.pname}/src/main.ts"

    runHook postInstall
  '';

  disallowedReferences = [ nodejs ];

  meta = {
    description = "Matrix bot that syncs chat discussions with GitHub issues";
    homepage = "https://github.com/Lhcfl/github-issue-sync-bot";
    # Upstream does not specify a license.
    license = lib.licenses.unfree;
    maintainers = with lib.maintainers; [ moraxyc ];
    mainProgram = "github-issue-sync-bot";
    platforms = nodejs-slim.meta.platforms;
  };
})
