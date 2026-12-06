{
  lib,
  stdenv,
  fetchurl,
  writeShellApplication,
  curl,
  jq,
  common-updater-scripts,
}:

# stalker-gamma-cli needs newer browser impersonation targets than nixpkgs'
# curl-impersonate provides. Upstream ships the library prebuilt for Linux and
# its own Makefile uses that artifact, so package it instead of rebuilding the
# whole BoringSSL/curl superbuild. update.sh follows the latest release.
stdenv.mkDerivation (finalAttrs: {
  pname = "curl-impersonate-bin";
  version = "2.4.1";

  src = fetchurl (
    if stdenv.hostPlatform.isAarch64 then
      {
        url = "https://github.com/lexiforest/curl-impersonate/releases/download/v${finalAttrs.version}/libcurl-impersonate-v${finalAttrs.version}.aarch64-linux-gnu.tar.gz";
        hash = "sha256-o01/VICFquaNJE6Gi+I6yJBUf0pRZd23Z85SlvyZ/Sw=";
      }
    else
      {
        url = "https://github.com/lexiforest/curl-impersonate/releases/download/v${finalAttrs.version}/libcurl-impersonate-v${finalAttrs.version}.x86_64-linux-gnu.tar.gz";
        hash = "sha256-Acz8cUNikmAABfrm8AttjseiX6gmlGFA2uIeCp5F04Q=";
      }
  );

  # The tarball is flat, and unpackPhase would otherwise pick its only
  # directory (include/) as the source root.
  sourceRoot = ".";

  passthru.updateScript = "${
    writeShellApplication {
      name = "update-curl-impersonate-bin";

      runtimeInputs = [
        curl
        jq
        common-updater-scripts
      ];

      text = builtins.readFile ./update.sh;
    }
  }/bin/update-curl-impersonate-bin";

  installPhase = ''
    runHook preInstall

    install -Dm644 -t $out/share/licenses/curl-impersonate LICENSE*
    mkdir -p $out/lib
    cp -a libcurl-impersonate.so* $out/lib/

    runHook postInstall
  '';

  meta = {
    description = "Prebuilt libcurl-impersonate shared library with the browser impersonation targets stalker-gamma-cli needs";
    homepage = "https://github.com/lexiforest/curl-impersonate";
    changelog = "https://github.com/lexiforest/curl-impersonate/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      curl
      mit
    ];
    maintainers = [ lib.maintainers.ataraxiasjel ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
