{
  lib,
  stdenvNoCC,
  fetchurl,
  makeBinaryWrapper,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "cua-driver";
  version = "0.91.1";

  src = fetchurl {
    url = "https://github.com/trycua/cua/releases/download/cua-driver-rs-v${finalAttrs.version}/cua-driver-rs-${finalAttrs.version}-darwin-arm64.tar.gz";
    hash = "sha256-dSszJN9FoAgqo5wQXiTCbO04dOTBVDL6zOrCuEu8BDA=";
  };

  # Stripping or ad-hoc signing would replace the identity used for macOS permissions.
  dontFixup = true;
  nativeBuildInputs = [makeBinaryWrapper];
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/share/doc/cua-driver"
    cp -R CuaDriver.app "$out/Applications/"
    cp LICENSE THIRD_PARTY_NOTICES.md "$out/share/doc/cua-driver/"
    makeBinaryWrapper "$out/Applications/CuaDriver.app/Contents/MacOS/cua-driver" "$out/bin/cua-driver" \
      --set DO_NOT_TRACK 1 --set CUA_TELEMETRY 0
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    app="$out/Applications/CuaDriver.app"
    test -x "$app/Contents/MacOS/cua-driver"
    test -s "$app/Contents/_CodeSignature/CodeResources"
    grep -Fq '<string>${finalAttrs.version}</string>' "$app/Contents/Info.plist"
    ${lib.optionalString stdenvNoCC.hostPlatform.isDarwin ''
      /usr/bin/codesign --verify --deep --strict -R='identifier "com.trycua.driver" and anchor apple generic and certificate leaf[subject.OU] = "YCK386LBJ7"' "$app"
      "$out/bin/cua-driver" --version | grep -F '${finalAttrs.version}'
    ''}
  '';

  meta = {
    description = "Native desktop automation driver with CLI and MCP support";
    homepage = "https://github.com/trycua/cua/tree/main/libs/cua-driver";
    license = lib.licenses.mit;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "cua-driver";
    platforms = ["aarch64-darwin"];
  };
})
