{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  herdr-core ? null,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "hc-tui";
  version = "0.1.36";
  src = fetchurl {
    url = "https://github.com/followcat/hc-tui/releases/download/v${finalAttrs.version}/hc-tui-${finalAttrs.version}-x86_64-unknown-linux-musl.tar.gz";
    hash = "sha256-rSd1+PrTKAcAjamRKD3MxZevZyZofl4POYO2asiUkFc=";
  };

  sourceRoot = ".";
  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 hc-tui "$out/bin/hc-tui"
    install -Dm644 LICENSE NOTICE -t "$out/share/licenses/hc-tui"
    # Nixpkgs 26.05 lacks hc. Prefer an existing user-selected core.
    wrapProgram "$out/bin/hc-tui" \
      --set-default HC_TUI_NO_UPDATE_CHECK 1 \
      ${lib.optionalString (herdr-core != null) "--suffix PATH : ${lib.makeBinPath [ herdr-core ]}"}
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$TMPDIR" "$out/bin/hc-tui" --version | grep -Fx 'hc-tui ${finalAttrs.version}'
    runHook postInstallCheck
  '';

  meta = {
    description = "Terminal frontend for Herdr Core sessions";
    homepage = "https://github.com/followcat/hc-tui";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "hc-tui";
    platforms = [ "x86_64-linux" ];
  };
})
