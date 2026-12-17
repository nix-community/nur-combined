{
  lib, stdenv, stdenvNoCC, libarchive, makeWrapper, patchelf, autoPatchelfHook,
  alsa-lib, bzip2, fontconfig, freetype, glib, libGL, libdrm, libgbm, libice,
  libpng, libpulseaudio, libsm, libx11, libxcb, libxcb-image, libxcb-keysyms,
  libxcb-render-util, libxcb-wm, libxext, libxi, libxkbcommon, libxrender,
  libxtst, wayland, zlib, coreutils, src, version,
}:
stdenvNoCC.mkDerivation {
  pname = "deveco-emulator";
  inherit src version;
  nativeBuildInputs = [ libarchive makeWrapper patchelf autoPatchelfHook ];
  buildInputs = [
    stdenv.cc.cc.lib alsa-lib bzip2 fontconfig freetype glib libGL libdrm libgbm
    libice libpng libpulseaudio libsm libx11 libxcb libxcb-image libxcb-keysyms
    libxcb-render-util libxcb-wm libxext libxi libxkbcommon libxrender libxtst wayland zlib
  ];
  dontUnpack = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/opt"
    bsdtar -xf "$src" -C "$out/opt" --strip-components 1 \
      command-line-tools/emulator command-line-tools/{LICENSE,NOTICE}.txt
    chmod -R u+rwX,go+rX "$out/opt"
    cd "$out/opt/emulator"
    chmod +x Emulator
    ln -s Emulator Emulator.exe
    for file in Emulator libavformat.so; do
      patchelf --replace-needed libbz2.so.1.0 libbz2.so.1 "$file"
    done
    for file in libav*.so libsw*.so; do
      soname=$(patchelf --print-soname "$file")
      if [[ "$soname" == "$file".+([0-9]) && ! -e "$soname" ]]; then
        ln -s "$file" "$soname"
      fi
    done
    makeWrapper "$PWD/Emulator" "$out/bin/hemulator" \
      --set QT_QPA_PLATFORM xcb --suffix PATH : "${lib.makeBinPath [ coreutils ]}"
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    file="$out/opt/emulator/Emulator"
    "$(patchelf --print-interpreter "$file")" --list "$file" >/dev/null
    test -x "$out/bin/hemulator"
  '';
  meta = {
    description = "Huawei emulator for HarmonyOS applications";
    homepage = "https://developer.huawei.com/consumer/cn/download/";
    platforms = [ "x86_64-linux" ];
    mainProgram = "hemulator";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
