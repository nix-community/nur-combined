# The npm package ships upstream's compiled ESM tree and QuickJS WASM with @parcel/watcher external
{
  lib,
  stdenv,
  autoPatchelfHook,
  buildNpmPackage,
  makeWrapper,
  nodejs_24,
  source,
}: let
  pkgDir = "$out/lib/node_modules/@obelisk-apps/cli";
in
  buildNpmPackage {
    pname = "obelisk";
    inherit (source) version npmDepsHash;

    # source.ts generates a private manifest depending on the published package, and its lock
    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [
        ./package.json
        ./package-lock.json
      ];
    };

    nodejs = nodejs_24;

    nativeBuildInputs =
      [makeWrapper]
      ++ lib.optionals stdenv.hostPlatform.isLinux [autoPatchelfHook];

    # Prebuilt @parcel/watcher links against libstdc++ and libgcc_s on Linux
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [stdenv.cc.cc.lib];

    # Platform prebuilds are already unpacked; skip build-from-source.js during npm rebuild
    npmRebuildFlags = ["--ignore-scripts"];

    dontNpmBuild = true;
    preferLocalBuild = true;

    # Packing the private manifest would ship nothing, so nest the resolved tree under pkgDir
    installPhase = ''
      runHook preInstall

      mkdir -p $(dirname ${pkgDir})
      mv node_modules/@obelisk-apps/cli ${pkgDir}
      find node_modules -maxdepth 1 -type d -empty -delete
      rm -rf node_modules/.bin node_modules/.package-lock.json
      mv node_modules ${pkgDir}/node_modules

      # Upstream only allowlists dist/ (../..) under Node --permission, hiding package.json outside $HOME
      substituteInPlace ${pkgDir}/dist/core/src/query-pool.js \
        --replace-fail \
        "    return resolve(workerDir, '../..');" \
        "    return resolve(workerDir, '../../..');"

      makeWrapper ${lib.getExe nodejs_24} $out/bin/obelisk \
        --add-flags ${pkgDir}/dist/cli/src/obelisk.js
      install -Dm644 ${pkgDir}/README.md -t $out/share/doc/obelisk

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      export HOME=$(mktemp -d)
      versionOutput="$($out/bin/obelisk --version)"
      grep -Fx '${source.version}' <<<"$versionOutput"

      $out/bin/obelisk --build >/dev/null
      ${lib.getExe nodejs_24} --input-type=module -e "
        import { createRequire } from 'node:module';
        import { createQueryPool } from '${pkgDir}/dist/core/src/core.js';

        const require = createRequire('${pkgDir}/package.json');
        const watcher = require('@parcel/watcher');
        if (typeof watcher.subscribe !== 'function') {
          throw new Error('@parcel/watcher failed to expose subscribe()');
        }

        const pool = createQueryPool({
          dbPath: process.env.HOME + '/.obelisk/obelisk.sqlite',
          concurrency: 1,
        });
        try {
          const res = await pool.runQuery({ script: 'return overview();' });
          if (!res || typeof res !== 'object') {
            throw new Error('unexpected overview() result');
          }
        } finally {
          await pool.close();
        }
      "

      test -f $out/share/doc/obelisk/README.md

      runHook postInstallCheck
    '';

    meta = {
      description = "Past coding-agent sessions indexed into one SQLite database, queryable by your agent";
      homepage = "https://github.com/tommy0103/obelisk";
      license = lib.licenses.agpl3Only;
      mainProgram = "obelisk";
      sourceProvenance = with lib.sourceTypes; [
        fromSource
        binaryBytecode
        binaryNativeCode
      ];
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
