{
  buildNpmPackage,
  git,
  lib,
  nodejs,
  nodejs-slim,
  procps,
  replaceVars,
  runCommand,
  runtimeShell,
  source,
  stdenv,
}: let
  # Keep process.execPath and npm under the same prefix.
  nodejsWithNpm = runCommand "nodejs-with-npm-${nodejs.version}" {inherit (nodejs) meta python version;} ''
    mkdir -p "$out/bin" "$out/lib/node_modules"
    cp ${lib.getExe nodejs-slim} "$out/bin/node"
    cp -R ${nodejs}/lib/node_modules/npm "$out/lib/node_modules/npm"
    ln -s ../lib/node_modules/npm/bin/npm-cli.js "$out/bin/npm"
  '';
  package = buildNpmPackage {
    pname = "opencode-model-router";
    version = lib.removePrefix "v" source.version;
    inherit (source) src;
    nodejs = nodejsWithNpm;

    patches = [
      # The Darwin sandbox cannot run this worker.
      ./nix_sandbox_test_exclusions.patch
      # Use Nix ps on Linux and BSD-compatible ps on Darwin.
      (replaceVars ./nix_sandbox_ps.patch {
        ps =
          if stdenv.hostPlatform.isLinux
          then lib.getExe' procps "ps"
          else "/bin/ps";
      })
      ./case_folding_test_assertions.patch
      ./nix_sandbox_restart.patch
      ./exited_hook_cleanup.patch
    ];

    npmDepsHash = "sha256-JkD4KudbPMjjxCwtDrDRcpPHqWwJTmPlECKocINonNI=";
    dontNpmBuild = true;
    doCheck = true;
    # Path fixtures recognise /tmp as external; isolate their sentinels there.
    preCheck = ''
      tmpdir="$(mktemp -d /tmp/opencode-model-router.XXXXXX)"
      export TMPDIR="$(cd -P "$tmpdir" && pwd)"
      export npm_config_cache="$TMPDIR/npm-cache"
      mkdir -p "$npm_config_cache"
      export OMR_NIX_BUILD=1

      export GIT_AUTHOR_NAME="nix builder"
      export GIT_AUTHOR_EMAIL="builder@nix.localhost"
      export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME"
      export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"

      unset NIX_NODEJS_BUILDNPMPACKAGE

      substituteInPlace test/unit/run-summary.test.ts test/unit/answer-dedup.test.ts \
        --replace-fail '#!/bin/sh' '#!${runtimeShell}'
    '';
    checkPhase = ''
      runHook preCheck
      ${lib.getExe nodejsWithNpm} ${nodejsWithNpm}/lib/node_modules/npm/bin/npm-cli.js run test -- \
        --maxWorkers=1 \
        --no-file-parallelism
      runHook postCheck
    '';
    nativeCheckInputs = [git nodejsWithNpm procps];
    passthru.plugin = "${package}/lib/node_modules/opencode-model-router";

    meta = {
      description = "OpenCode plugin that routes tasks to tiered subagents based on complexity";
      homepage = "https://github.com/marco-jardim/opencode-model-router";
      license = lib.licenses.gpl3Only;
      maintainers = with lib.maintainers; [attila];
      sourceProvenance = [lib.sourceTypes.fromSource];
    };
  };
in
  package
