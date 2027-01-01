{
  buildNpmPackage,
  fetchurl,
  gitMinimal,
  gnutar,
  gzip,
  lib,
  makeBinaryWrapper,
  nix-update-script,
  nodejs_26,
  openssh,
  versionCheckHook,
}:

buildNpmPackage (finalAttrs: {
  __structuredAttrs = true;

  pname = "pi-roam";
  version = "1.12.0";

  # The release tarball includes the model catalog needed for offline builds.
  src = fetchurl {
    url = "https://github.com/earendil-works/pi/releases/download/v${finalAttrs.version}/pi-${finalAttrs.version}-source.tar.gz";
    hash = "sha256-/RHHgoCtycLAbkwBPnY5xZjUzI6aJgwlFgwpTntkaJ0=";
  };

  # Roam deploys the matching daemon to each SSH target.
  piEnv = fetchurl {
    url = "https://registry.npmjs.org/@earendil-works/pi-env/-/pi-env-${finalAttrs.version}.tgz";
    hash = "sha256-/bg42jagW0QJcnyBm2hSTKplsgGjuOVVoz1FZ4pCVks=";
  };

  nodejs = nodejs_26;
  npmDepsHash = "sha256-JWqS+tRJQpaG5Jnb2+8ECpWKoDSmLWl4WOYA3ngzqqQ=";
  npmRebuildFlags = [ "--ignore-scripts" ];
  makeCacheWritable = true;

  strictDeps = true;
  nativeBuildInputs = [ makeBinaryWrapper ];

  # process.execPath resolves to nodejs-slim, which has no adjacent npm.
  postPatch = ''
    substituteInPlace apps/roam/src/plugin-sources/commands.ts \
      --replace-fail 'const bin = dirname(execPath);' \
        'const bin = execPath === process.execPath ? "${nodejs_26}/bin" : dirname(execPath);'
  '';

  buildPhase = ''
    runHook preBuild
    tar -xzf ${finalAttrs.piEnv} -C packages/env --strip-components=1 package/bin
    npm run release:roam:local -- --out "$TMPDIR/release" --skip-test
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck

    # Roam checks every parent of its config files. The sandbox maps / to nobody.
    cat > "$TMPDIR/ownership.cjs" <<'EOF'
    const fs = require("node:fs/promises");
    const { lstat } = fs;
    fs.lstat = async (path, options) => {
      const stat = await lstat(path, options);
      if (path === "/" || path === "/etc") stat.uid = options?.bigint ? 0n : 0;
      return stat;
    };
    EOF
    export NODE_OPTIONS="--require=$TMPDIR/ownership.cjs"
    export PI_ROAM_RELEASE="$TMPDIR/release/install"
    export NO_COLOR=1

    # The nested install and plugin scaffolding tests fetch packages from npm.
    cd apps/roam
    node --conditions=source --disable-warning=ExperimentalWarning --test \
      --test-force-exit --test-skip-pattern='nested install|makes a plugin' \
      test/release/*.test.ts test/plugin-sources/commands.test.ts
    cd ../..
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib"
    mv "$TMPDIR/release/install/node_modules" "$out/lib/"
    makeWrapper "$out/lib/node_modules/.bin/pi-roam" "$out/bin/pi-roam" \
      --suffix PATH : ${
        lib.makeBinPath [
          gitMinimal
          gnutar
          gzip
          openssh
        ]
      }
    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--custom-dep"
      "piEnv"
    ];
  };

  meta = {
    description = "Self-hosted workspace for Pi coding agents";
    homepage = "https://pi.dev/roam";
    changelog = "https://github.com/earendil-works/pi/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ merrkry ];
    mainProgram = "pi-roam";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
