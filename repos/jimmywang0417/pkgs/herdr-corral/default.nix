{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  bash,
  coreutils,
  git,
  gh,
  glib,
  jq,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "herdr-corral";
  version = "0.1.11";

  src = fetchurl {
    url = "https://github.com/xifan2333/herdr-corral/releases/download/v${finalAttrs.version}/herdr-corral-${finalAttrs.version}-x86_64.tar.xz";
    hash = "sha256-Eco3QxAFn65gclDa40Cu95ezarjfvQk3zwKqjGMpd3E=";
  };

  # The release manifest refers to scripts/seed-config.sh, omitted from the binary archive.
  sourceHash = "sha256-fGU9telGiEZEs3mneOxN5IKnMC/iGeptEOYg18Sgfuw=";
  pluginSource = fetchurl {
    url = "https://codeload.github.com/xifan2333/herdr-corral/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = finalAttrs.sourceHash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    plugin="$out/share/herdr-corral"
    install -Dm755 -t "$out/bin" bin/corral bin/corral-github
    cp -r share "$out/"
    tar -xzf "$pluginSource" --strip-components=1 -C "$plugin" \
      "herdr-corral-$version/scripts/seed-config.sh"
    substituteInPlace "$plugin/herdr-plugin.toml" \
      --replace-fail '"bash"' '"${lib.getExe bash}"' \
      --replace-fail '["corral"]' "[\"$out/bin/corral\"]"
    for script in "$plugin"/scripts/*.sh; do
      sed -i "2i export PATH=$out/bin:${lib.makeBinPath [ coreutils jq ]}:\$PATH" "$script"
    done
    for exe in corral corral-github; do
      wrapProgram "$out/bin/$exe" \
        --prefix PATH : "$out/bin:${lib.makeBinPath [ bash coreutils git gh glib ]}"
    done

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config"
    mkdir -p "$HOME"
    test "$(echo '[]' | "$out/bin/corral" --launch-decision)" = OPEN
    status=0
    "$out/bin/corral-github" 2>usage || status=$?
    test "$status" = 2
    grep -Fq 'usage: corral-github' usage
    test -x "$out/share/herdr-corral/scripts/seed-config.sh"
    grep -Fq "version = \"$version\"" "$out/share/herdr-corral/herdr-plugin.toml"
    runHook postInstallCheck
  '';

  meta = {
    description = "Terminal file explorer, source control and GitHub sidebar for Herdr";
    homepage = "https://github.com/xifan2333/herdr-corral";
    license = lib.licenses.mit;
    mainProgram = "corral";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
