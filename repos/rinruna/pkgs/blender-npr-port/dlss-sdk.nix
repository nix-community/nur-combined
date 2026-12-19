# NVIDIA DLSS/NGX SDK, pinned to the version Blender 5.3's buildbot uses.
# Non-free: ships the headers and the redistributable Linux feature libraries.
{ lib, stdenvNoCC, fetchFromGitHub }:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "nvidia-dlss-sdk";
  version = (lib.importJSON ./deps-info.json).dlss.version;

  src = fetchFromGitHub {
    owner = "NVIDIA";
    repo = "DLSS";
    tag = "v${finalAttrs.version}";
    hash = (lib.importJSON ./deps-info.json).dlss.hash;
  };

  dontConfigure = true;
  dontBuild = true;
  # Keep the prebuilt libraries byte-identical to NVIDIA's release.
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/include $out/lib
    cp include/*.h $out/include/
    cp -a lib/Linux_x86_64/rel/*.so.* $out/lib/
    runHook postInstall
  '';

  meta = {
    description = "NVIDIA DLSS/NGX SDK headers and Linux runtime libraries";
    homepage = "https://github.com/NVIDIA/DLSS";
    license = lib.licenses.unfreeRedistributable;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
})
