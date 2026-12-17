{ lib, stdenv, stdenvNoCC, unzip, autoPatchelfHook, src, version }:

# The 2 GiB+ ZIP is shared, but this derivation never expands the SDK or IDE.
stdenvNoCC.mkDerivation {
  pname = "hdc";
  inherit version src;
  dontUnpack = true;
  dontBuild = true;
  nativeBuildInputs = [ unzip autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];
  installPhase = ''
    runHook preInstall
    base=command-line-tools
    tools=$base/sdk/default/openharmony/toolchains
    unzip -q "$src" "$tools/hdc" "$tools/libusb_shared.so" "$tools/NOTICE.txt" \
      "$base/LICENSE.txt" "$base/NOTICE.txt"
    install -Dm755 "$tools/hdc" "$out/bin/hdc"
    install -Dm644 "$tools/libusb_shared.so" "$out/lib/libusb_shared.so"
    install -Dm644 "$tools/NOTICE.txt" "$out/share/licenses/hdc/toolchains-NOTICE.txt"
    install -m644 "$base/"{LICENSE,NOTICE}.txt "$out/share/licenses/hdc/"
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    "$out/bin/hdc" -v
  '';
  meta = {
    description = "HarmonyOS Device Connector from Huawei Command Line Tools";
    homepage = "https://developer.huawei.com/consumer/cn/download/";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "hdc";
    # Prefer this executable over the CLT's compatibility link when both
    # are selected in a Nix profile.
    priority = 4;
  };
}
