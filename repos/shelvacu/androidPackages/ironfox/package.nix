{
  lib,
  stdenvNoCC,
  androidenv,
  fetchurl,
  python3,
  unzip,
}:
let
  version = "162.0";
  buildTools = builtins.head (androidenv.composeAndroidPackages {
    buildToolsVersions = [ "35.0.0" ];
  }).build-tools;
  zipalign = "${buildTools}/libexec/android-sdk/build-tools/35.0.0/zipalign";

  buildApk =
    abi: hash:
    stdenvNoCC.mkDerivation {
      pname = "ironfox-${abi}";
      inherit version;

      src = fetchurl {
        url = "https://releases.ironfoxoss.org/ironfox/releases/${version}/${abi}/ironfox-${version}-${abi}.apk";
        inherit hash;
      };

      dontUnpack = true;
      dontFixup = true;
      nativeBuildInputs = [ python3 unzip ];

      buildPhase = ''
        runHook preBuild

        asset=mobile/android/fenix/app/src/main/assets/lowMediumErrorPages.js
        mkdir -p "$(dirname "$asset")"
        unzip -p "$src" assets/lowMediumErrorPages.js > "$asset"
        patch --batch --fuzz=0 -p1 < ${./fenix-show-request-error-details.patch}

        python3 ${./repack.py} "$src" "$asset" ${./network-error-prefs.js} ${abi} unaligned.apk
        ${zipalign} -P 16 4 unaligned.apk ironfox.apk
        ${zipalign} -c -P 16 4 ironfox.apk

        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        install -Dm644 ironfox.apk "$out/apk/release/ironfox-${version}-${abi}-unsigned.apk"
        runHook postInstall
      '';

      passthru = {
        applicationIds = [ "org.ironfoxoss.ironfox" ];
        inherit x86_64;
      };

      meta = {
        description = "IronFox for Android with HTTP and Gecko error details";
        homepage = "https://ironfoxoss.org/";
        license = lib.licenses.mpl20;
        platforms = [ "x86_64-linux" ];
      };
    };

  x86_64 = buildApk "x86_64" "sha256-rcCY8ecbsdrhc4yCMnygQ9Ziuc9cTicwF8drFOkx8cU=";
in
buildApk "arm64-v8a" "sha256-ZJV5mWMb1hXBViMkUp5vM+OriREJvmE9E+h2HkRyC5U="
