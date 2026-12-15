{
  lib,
  stdenv,
  appimageTools,
  asar,
  autoPatchelfHook,
  desktop-file-utils,
  electron_44,
  electron_45 ? null,
  electronRuntime ? if electron_45 != null then electron_45 else electron_44,
  fetchurl,
  jq,
  makeWrapper,
}:
let
  pname = "token-monitor";
  inherit (import ./sources.nix) version hash;
  src = fetchurl {
    url = "https://github.com/Javis603/token-monitor/releases/download/v${version}/Token-Monitor-${version}.AppImage";
    inherit hash;
  };
  contents = appimageTools.extract { inherit pname version src; };
in
stdenv.mkDerivation {
  inherit pname version;
  passthru = { inherit src contents; };
  dontUnpack = true;
  dontBuild = true;
  nativeBuildInputs = [
    asar
    autoPatchelfHook
    desktop-file-utils
    jq
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall
    # Only the app and its data belong in the output. Nixpkgs supplies Electron.
    app="$out/share/token-monitor"
    mkdir -p "$app" "$out/bin"
    asar extract "${contents}/resources/app.asar" "$app"
    jq -e --arg version "$version" '.name == "token-monitor" and .version == $version' "$app/package.json"
    # Under the system Electron app.isPackaged is false. Never load a .env
    # from the directory where the user happened to invoke the launcher.
    substituteInPlace "$app/src/electron/main.js" \
      --replace-fail 'if (!app.isPackaged) loadDotEnv();' ""
    rm -r "$app/node_modules/@koromix/koffi-linux-x64/musl_x64"

    # This app's fork of tokscale adds session/workspace grouping. Keep it
    # private and patch its ELF loader along with the glibc Koffi addon.
    chmod +x "$app/node_modules/@tokscale/cli-linux-x64-gnu/bin/tokscale"
    makeWrapper "${lib.getExe electronRuntime}" "$out/bin/token-monitor" \
      --run 'if [[ $# == 1 && $1 == --version ]]; then echo "Token Monitor ${version}"; exit 0; fi' \
      --add-flags "$app"

    desktop="$out/share/applications/token-monitor.desktop"
    install -Dm644 "${contents}/token-monitor.desktop" "$desktop"
    substituteInPlace "$desktop" \
      --replace-fail 'Exec=AppRun --no-sandbox %U' 'Exec=token-monitor %U'
    desktop-file-validate "$desktop"
    grep -Fx 'X-AppImage-Version=${version}' "$desktop"
    icon=share/icons/hicolor/1024x1024/apps/token-monitor.png
    install -Dm644 "${contents}/usr/$icon" "$out/$icon"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    "$out/bin/token-monitor" --version | grep -Fx "Token Monitor $version"
    cd "$out/share/token-monitor"
    sessions="$HOME/.codex/sessions/2026/12/15"
    mkdir -p "$sessions"
    cp ${./test-usage.jsonl} "$sessions/rollout-2026-12-15T11-00-00-12345678-1234-5678-9123-456789012345.jsonl"
    node_modules/@tokscale/cli-linux-x64-gnu/bin/tokscale \
      --offline --bucket-timezone UTC --json --client codex --group-by client,workspace,session,model \
      | jq -e '.entries[0] | .workspaceKey == "/workspace/demo" and (.sessionId | length > 0) and .input == 41 and .output == 17'
    ELECTRON_RUN_AS_NODE=1 ${lib.getExe electronRuntime} -e '
      require("koffi").load("libc.so.6")
      const status = require("./src/shared/collector").getTokscaleStatus()
      if (status.current.source !== "bundled" || !status.bundledBuild) process.exit(1)
    '
    runHook postInstallCheck
  '';

  meta = {
    description = "Live token usage, costs and quota dashboard for coding tools";
    homepage = "https://github.com/Javis603/token-monitor";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "token-monitor";
    platforms = [ "x86_64-linux" ];
  };
}
