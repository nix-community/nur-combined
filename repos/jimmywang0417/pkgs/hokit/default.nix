{
  appimageTools,
  fetchurl,
  jre,
  lib,
}:
assert lib.assertMsg (lib.versionAtLeast jre.version "11") "hokit requires Java 11 or later for app signing";
let
  pname = "hokit";
  version = "2.1.1";
  src = fetchurl {
    url = "https://github.com/yabi-zzh/HoKit/releases/download/v${version}/HoKit-linux-x86_64-${version}.AppImage";
    hash = "sha256-c9mKuLglxn9EDEPsvDpTAR4JF48+9adHMTBt3rkHJtI=";
  };
  contents = appimageTools.extract {
    inherit pname version src;

    # HoKit accepts Java 11+ from the system and falls back to this path.
    postExtract = ''
      runtime="$out/resources/assets/tools/jre"
      test -f "$runtime/bin/java"
      rm -r "$runtime"
      ln -s "${jre.home}" "$runtime"
      test -x "$runtime/bin/java"
    '';
  };
in
appimageTools.wrapAppImage {
  inherit pname version;
  src = contents;
  passthru = { inherit src; };

  extraInstallCommands = ''
    install -Dm644 ${contents}/ho-kit.desktop "$out/share/applications/hokit.desktop"
    substituteInPlace "$out/share/applications/hokit.desktop" \
      --replace-fail 'Exec=AppRun' 'Exec=hokit'
    (
      cd ${contents}/usr/share
      for icon in icons/hicolor/*/apps/ho-kit.png; do
        install -Dm644 "$icon" "$out/share/$icon"
      done
    )
  '';

  meta = {
    description = "HarmonyOS NEXT development toolkit for screen mirroring, profiling, and app signing";
    homepage = "https://github.com/yabi-zzh/HoKit";
    changelog = "https://github.com/yabi-zzh/HoKit/releases/tag/v${version}";
    license = lib.licenses.unfree;
    mainProgram = "hokit";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
