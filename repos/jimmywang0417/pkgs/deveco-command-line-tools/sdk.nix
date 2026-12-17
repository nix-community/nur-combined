{
  lib, stdenv, stdenvNoCC, libarchive, jq, autoPatchelfHook, makeWrapper,
  patchelf, bash, python312, perl, curl, fontconfig, freetype, libGL,
  libx11, libxcb, zlib, src, version,
}:
let
  hostTools = import ../ohos-sdk/host-tools.nix { inherit lib python312; };
in
stdenvNoCC.mkDerivation {
  pname = "deveco-sdk";
  inherit src version;
  nativeBuildInputs = [ libarchive jq autoPatchelfHook makeWrapper patchelf ];
  buildInputs = [
    stdenv.cc.cc.lib bash python312 perl curl fontconfig freetype libGL libx11 libxcb zlib
  ];
  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;
  dontPatchShebangs = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share"
    bsdtar -xf "$src" -C "$out/share" --strip-components 1 \
      command-line-tools/sdk command-line-tools/{version,LICENSE,NOTICE}.txt
    chmod -R u+rwX,go+rX "$out/share"
    grep -Fx "# Version: $version" "$out/share/version.txt"
    root="$out/share/sdk/default"
    sdk="$root/openharmony"
    jq -e '.data.releaseType == "Release" and (.data.apiVersion | tonumber > 0)' "$root/sdk-pkg.json"
    test -s "$root/hms/toolchains/uni-package.json"
    ${hostTools.install}
    runHook postInstall
  '';
  postFixup = hostTools.postFixup + ''
    addAutoPatchelfSearchPath --no-recurse "$preview"
    autoPatchelf "$root/hms/toolchains"
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    "$tools/hdc" -v
    "$tools/restool" -v
    echo 'console.log("HarmonyOS");' > hello.js
    "$sdk/ets/build-tools/ets-loader/bin/ark/build/bin/es2abc" --output hello.abc hello.js
    test -s hello.abc
    printf '#include <stdio.h>\nint main(void) { return puts("test"); }\n' > hello.c
    "$llvm/bin/aarch64-unknown-linux-ohos-clang" hello.c -o hello
    "$llvm/bin/llvm-readelf" -h hello | grep -E 'Machine: +AArch64'
  '';
  meta = {
    description = "HarmonyOS SDK bundled with Huawei Command Line Tools";
    homepage = "https://developer.huawei.com/consumer/cn/download/";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
