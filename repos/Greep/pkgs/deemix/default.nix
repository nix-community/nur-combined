{
  lib,
  stdenv,
  fetchFromGitHub,
  makeWrapper,
  python3,
  nodejs_24,
  pnpm_11,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpmBuildHook,
  maintainers,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "deemix";
  version = "5.0.2";

  src = fetchFromGitHub {
    owner = "bambanah";
    repo = "deemix";
    tag = "deemix-webui@${finalAttrs.version}";
    hash = "sha256-H0LG+rJiro/Uaqu0sMUTVLNQtRkxWIPiSPJzTHW6LGo=";
  };

  __structuredAttrs = true;

  pnpmDeps = fetchPnpmDeps {
    pnpm = pnpm_11;
    inherit (finalAttrs) pname version src;
    fetcherVersion = 4;
    hash = "sha256-YuMI3uvLa8gk0rr4osQ6GvKDaEBkabRqGXUXsmUc1jM=";
  };

  nativeBuildInputs = [
    nodejs_24
    pnpm_11
    pnpmConfigHook
    pnpmBuildHook
    python3
    makeWrapper
  ];

  preBuild = ''
    patchShebangs node_modules packages/*/node_modules
    # package.json pins a newer pnpm than nixpkgs ships, so every pnpm
    # invocation would try to download that version from the registry, which
    # the sandbox has no network for. This has to go in pnpm-workspace.yaml:
    # pnpm 11 reads its settings from there rather than .npmrc, and turbo does
    # not forward undeclared env vars to the task processes that run the
    # per-package builds.
    echo 'pmOnFail: ignore' >> pnpm-workspace.yaml
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/deemix
    cp -r . $out/share/deemix/

    makeWrapper ${nodejs_24}/bin/node $out/bin/deemix-webui \
      --add-flags $out/share/deemix/packages/webui/dist/main.js \
      --set NODE_ENV production

    makeWrapper ${nodejs_24}/bin/node $out/bin/deemix-cli \
      --add-flags $out/share/deemix/packages/cli/dist/main.cjs

    # The CLI calls itself "deemix" and that is also the name used by the
    # upstream Docker image, so expose it under both names.
    ln -s deemix-cli $out/bin/deemix

    runHook postInstall
  '';

  meta = with lib; {
    description = "Deezer downloader (Web UI and CLI)";
    homepage = "https://github.com/bambanah/deemix";
    changelog = "https://github.com/bambanah/deemix/releases";
    license = licenses.gpl3Only;
    sourceProvenance = with sourceTypes; [ fromSource ];
    platforms = platforms.unix;
    mainProgram = "deemix";
    maintainers = with maintainers; [ greep ];
  };
})
