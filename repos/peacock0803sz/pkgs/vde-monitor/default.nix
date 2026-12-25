{ lib, stdenv, fetchFromGitHub, fetchPnpmDeps, nodejs_24, pnpm_11, pnpmConfigHook, makeWrapper }:
stdenv.mkDerivation (finalAttrs: {
  pname = "vde-monitor";
  version = "0.14.23";

  src = fetchFromGitHub {
    owner = "yuki-yano";
    repo = "vde-monitor";
    tag = "v${finalAttrs.version}";
    hash = "sha256-/c0dd3VPpq+Erjcx5ZpDEtX6EXNj2VPK8NUEv/7X5uw=";
  };

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    hash = "sha256-sr5rUd3MjE9TN3+knEOOwxgzgWnFffK0FyQdou8kGw8=";
  };

  nativeBuildInputs = [
    nodejs_24
    pnpm_11
    pnpmConfigHook
    makeWrapper
  ];

  buildPhase = ''
    runHook preBuild
    pnpm build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/vde-monitor $out/bin
    cp -r dist node_modules package.json $out/lib/vde-monitor/

    # The pnpm workspace members (@vde-monitor/*) are symlinked into the hoisted
    # fallback dir, but their targets (apps/, packages/) are not installed.
    # tsdown bundles them into dist/, so they are unused at runtime.
    rm -rf $out/lib/vde-monitor/node_modules/.pnpm/node_modules/@vde-monitor

    # pnpm 11 records a random ID per recursive run here, and pnpmConfigHook
    # does not strip it, which would make the output unreproducible.
    rm -rf $out/lib/vde-monitor/node_modules/.pnpm-task-run-state-v1

    makeWrapper ${lib.getExe nodejs_24} $out/bin/vde-monitor \
      --add-flags $out/lib/vde-monitor/dist/index.js
    makeWrapper ${lib.getExe nodejs_24} $out/bin/vde-monitor-hook \
      --add-flags $out/lib/vde-monitor/dist/vde-monitor-hook.js
    runHook postInstall
  '';

  meta = {
    description = "Monitor coding sessions across supported terminal backends with a web UI";
    homepage = "https://github.com/yuki-yano/vde-monitor";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    mainProgram = "vde-monitor";
  };
})
