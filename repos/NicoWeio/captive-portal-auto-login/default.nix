{ lib
, stdenvNoCC
, fetchFromGitHub
, gradle_9
, makeWrapper
, jre_headless
, networkmanager
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "captive-portal-auto-login";
  version = "301-2abe06b-20261018";

  src = fetchFromGitHub {
    owner = "binarynoise";
    repo = "CaptivePortalAutoLogin";
    tag = finalAttrs.version;
    hash = "sha256-wqlDs8BncqSJQ86tgXYvwEf0M0V2DbAVHHsdt9oPIr0=";
  };

  patches = [ ./skip-android.patch ];

  nativeBuildInputs = [ gradle_9 makeWrapper ];
  mitmCache = gradle_9.fetchDeps {
    attrPath = "captivePortalAutoLogin";
    pkg = finalAttrs.finalPackage;
    data = ./gradle-deps.json;
  };
  gradleBuildTask = ":linux:shadowJar";
  gradleUpdateTask = finalAttrs.gradleBuildTask;
  gradleFlags = [ "--configure-on-demand" "-PskipAndroid=true" ];
  dontUseGradleCheck = true;

  installPhase = ''
    runHook preInstall
    install -Dm444 linux/build/libs/linux-shadow.jar \
      "$out/share/java/captive-portal-auto-login.jar"
    makeWrapper ${jre_headless}/bin/java "$out/bin/captive-portal-auto-login" \
      --prefix PATH : ${lib.makeBinPath [ networkmanager ]} \
      --add-flags "-jar $out/share/java/captive-portal-auto-login.jar"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/captive-portal-auto-login" --help
    runHook postInstallCheck
  '';

  passthru.updateDeps = finalAttrs.mitmCache.updateScript;

  meta = {
    description = "Automatically solve supported captive portals";
    homepage = "https://github.com/binarynoise/CaptivePortalAutoLogin";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ fromSource binaryBytecode ];
    platforms = lib.platforms.linux;
    mainProgram = "captive-portal-auto-login";
  };
})
