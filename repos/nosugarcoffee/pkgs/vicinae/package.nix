# nixpkgs' vicinae is Linux-only, so this repacks upstream's notarized macOS
# app. fixup is skipped: patching a Mach-O would break the Developer ID
# signature that Accessibility grants are tied to.
{
  lib,
  stdenvNoCC,
  fetchurl,
}:
let
  pin = import ../../lib/release-pin.nix {
    inherit lib fetchurl;
  } ./pin.json stdenvNoCC.hostPlatform.system;
in
stdenvNoCC.mkDerivation {
  pname = "vicinae";
  inherit (pin) version src;

  sourceRoot = ".";

  unpackPhase = ''
    runHook preUnpack
    mkdir vicinae-mounted
    /usr/bin/hdiutil attach -quiet -readonly -nobrowse -mountpoint "$PWD/vicinae-mounted" "$src"
    cp -R vicinae-mounted/Vicinae.app .
    /usr/bin/hdiutil detach -quiet "$PWD/vicinae-mounted"
    rmdir vicinae-mounted
    runHook postUnpack
  '';

  dontPatch = true;
  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications"
    cp -R Vicinae.app "$out/Applications/"
    runHook postInstall
  '';

  meta = {
    description = "Native command palette and launcher compatible with Raycast extensions (official signed release)";
    homepage = "https://vicinae.com/";
    changelog = "https://github.com/vicinaehq/vicinae/releases/tag/v${pin.version}";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    inherit (pin) platforms;
  };
}
