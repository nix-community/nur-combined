{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  makeBinaryWrapper,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "ardia";
  version = "0.2.53";
  src = fetchurl {
    url = "https://github.com/ardia-browser/ardia/releases/download/v${finalAttrs.version}/Ardia-${finalAttrs.version}.dmg";
    hash = "sha256-addy8Totm9ZSgq3yEA1Jd1AZ4GKGdlQIdiD3Mz9AtKk=";
  };

  # The app's signed Info.plist pins the matching standalone CLI archive.
  cliVersion = "0.11.0";
  cli = fetchurl {
    url = "https://github.com/ardia-browser/plugins/releases/download/cli-v${finalAttrs.cliVersion}/ardia-cli-${finalAttrs.cliVersion}-macos-arm64.tar.gz";
    hash = "sha256-OgVcoby3Chp5cuHV2W56aLggn7Gkzu9R2Pt67wKG088=";
  };

  # The DMG uses APFS. Keep the signed Chromium framework and helpers intact.
  nativeBuildInputs = [_7zz makeBinaryWrapper];
  dontUnpack = true;
  dontFixup = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/libexec/cli/current"
    7zz x -y "$src" -o"$out/Applications" 'Ardia.app/*' >/dev/null
    tar xzf "$cli" -C "$out/libexec/cli/current" --strip-components=1
    makeBinaryWrapper "$out/libexec/cli/current/bin/ardia" "$out/bin/ardia" \
      --set ARDIA_CLI_HOME "$out/libexec/cli" --set ARDIA_TELEMETRY off
    makeBinaryWrapper "$out/Applications/Ardia.app/Contents/MacOS/Ardia" "$out/bin/ardia-browser" \
      --set ARDIA_DISABLE_UPDATE_PREWARM 1 --set ARDIA_TELEMETRY off
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    app="$out/Applications/Ardia.app"
    test -x "$app/Contents/MacOS/Ardia"
    test -s "$app/Contents/_CodeSignature/CodeResources"
    test -x "$app/Contents/Frameworks/Chromium Framework.framework/Chromium Framework"
    grep -Fq '<string>${finalAttrs.version}</string>' "$app/Contents/Info.plist"
    grep -Fq 'ardia-cli-${finalAttrs.cliVersion}-macos-arm64.tar.gz' "$app/Contents/Info.plist"
    test -x "$out/libexec/cli/current/bin/ardia"
    ${lib.optionalString stdenvNoCC.hostPlatform.isDarwin ''
      /usr/bin/codesign --verify --deep --strict -R='identifier "com.ardia.browser" and anchor apple generic and certificate leaf[subject.OU] = "U5L5T3NGVV"' "$app"
      "$out/bin/ardia" --version | grep -F '${finalAttrs.cliVersion}'
    ''}
  '';

  meta = {
    description = "Chromium browser with a collapsible sidebar, split views and automation CLI";
    homepage = "https://ardia.dev";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "ardia-browser";
    platforms = ["aarch64-darwin"];
  };
})
