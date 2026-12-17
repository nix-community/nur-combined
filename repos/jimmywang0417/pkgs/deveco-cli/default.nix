{
  lib,
  stdenvNoCC,
  nodejs_24,
  importNpmLock,
  makeWrapper,
  deveco-command-line-tools,
}:
let
  packageLock = lib.importJSON ./package-lock.json;
  release = packageLock.packages."node_modules/@deveco/deveco-cli";
  inherit (release) version;

  # Keep the runtime independent of Huawei downloads for the update check.
  # The npm postinstall would spawn a background documentation indexer.
  modules = importNpmLock.buildNodeModules {
    package = packageLock.packages."";
    inherit packageLock;
    nodejs = nodejs_24;
    derivationArgs = {
      inherit version;
      npmFlags = [ "--ignore-scripts" ];

      # copyFileSync preserves the store's read-only mode. The scaffold
      # immediately edits these files. Create them with the user's umask.
      postInstall = ''
        substituteInPlace "$out/node_modules/@deveco/deveco-cli/dist/cli.js" \
          --replace-fail 'me.copyFileSync(r,o)' 'me.writeFileSync(o,me.readFileSync(r))'
      '';
    };
  };

  mkCli = tools: stdenvNoCC.mkDerivation {
    pname = if tools == null then "deveco-cli-runtime" else "deveco-cli";
    inherit version;
    dontUnpack = true;
    dontBuild = true;
    nativeBuildInputs = [ makeWrapper ];

    installPhase = ''
      runHook preInstall
      flags=()
      ${lib.optionalString (tools != null) ''
        clt="${tools}/opt/command-line-tools"
        flags+=(--set DEVECO_CLI_CLT_PATH "$clt"
                --set DEVECO_NODE_HOME "$clt/tool/node"
                --set DEVECO_SDK_HOME "$clt/sdk"
                --set JAVA_HOME "$clt/tool/jre"
                --prefix PATH : "$clt/tool/node/bin:$clt/tool/jre/bin:${tools}/bin"
                --suffix PATH : "${tools.runtimePath}")
      ''}
      makeWrapper ${lib.getExe nodejs_24} "$out/bin/devecocli" \
        --add-flags "${modules}/node_modules/@deveco/deveco-cli/dist/cli.js" \
        --set DEVECO_CLI_DISABLE_UPDATE all \
        --set-default DEVECO_CLI_DISABLE_TELEMETRY 1 \
        "''${flags[@]}"
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      export HOME="$TMPDIR/check-home"
      mkdir -p "$HOME"
      test "$(ls -A "$out/bin")" = devecocli
      test "$("$out/bin/devecocli" --version)" = "$version"
      "$out/bin/devecocli" --help >/dev/null
      ${lib.optionalString (tools == null) ''
        # CI has no licensed toolchain. Use the built-in scaffold fallback.
        export DEVECO_CLI_SKIP_VERSION_CHECK=1
      ''}
      "$out/bin/devecocli" create --app-name NixCheck
      test -s NixCheck/build-profile.json5
      test -w NixCheck/entry/src/main/ets/pages/Index.ets
      runHook postInstallCheck
    '';

    passthru = lib.optionalAttrs (tools != null) {
      tests.runtime = mkCli null;
    };

    meta = {
      description = "Huawei DevEco CLI for HarmonyOS application development";
      homepage = "https://developer.huawei.com/consumer/cn/doc/doccenter-deveco-studio/ide-deveco-cli-overview";
      mainProgram = "devecocli";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
    };
  };
in
mkCli deveco-command-line-tools
