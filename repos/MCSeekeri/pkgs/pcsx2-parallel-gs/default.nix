{
  lib,
  pcsx2,
  fetchgit,
  git,
}:

let
  parallelGs = fetchgit {
    url = "https://github.com/Arntzen-Software/parallel-gs";
    rev = "e687f142dfdbe5ce43539528a45496023f74fa2d";
    fetchSubmodules = false;
    hash = "sha256-nuRCii9mEFmC7PXUu67LGbvIP9YZDgKjEvYOhqHpGBM=";
  };

  granite = fetchgit {
    url = "https://github.com/Themaister/Granite";
    rev = "efc0d336c24ddeb344cf916e663d174a79d8e38c";
    fetchSubmodules = false;
    hash = "sha256-5U5QdEDcsZWIdCCO47ueRV635IredrDQoE3UinJX9E4=";
  };

  volk = fetchgit {
    url = "https://github.com/zeux/volk";
    rev = "d1d31f1adb443dcfcc11123e54e093d9b612fc29";
    fetchSubmodules = false;
    hash = "sha256-S3u6Ym8CmQtitI1wo/5NI98mQ5cg0MsEtKUWmxXEbUw=";
  };

  vulkanHeaders = fetchgit {
    url = "https://github.com/KhronosGroup/Vulkan-Headers";
    rev = "b32b336a4e540ca06c830c48deee337b6f5bca20";
    fetchSubmodules = false;
    hash = "sha256-UNo7AX29f10d9tMX+02M5oh2BZzrwrHKGRnmBbVDjf0=";
  };
in
pcsx2.overrideAttrs (old: {
  pname = "pcsx2-parallel-gs";

  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ git ];

  postPatch = (old.postPatch or "") + ''
    git apply --ignore-whitespace ${./patches/0001-Early-integration-of-parallel-GS.patch}
    git apply --ignore-whitespace ${./patches/0002-Add-new-analog-video-options.patch}
    git apply --ignore-whitespace ${./patches/0003-Hook-up-ImGui-UI-support.patch}

    mkdir -p pcsx2/GS
    cp -r ${parallelGs} pcsx2/GS/parallel-gs
    chmod -R u+w pcsx2/GS/parallel-gs

    rm -rf pcsx2/GS/parallel-gs/Granite
    cp -r ${granite} pcsx2/GS/parallel-gs/Granite
    chmod -R u+w pcsx2/GS/parallel-gs/Granite

    rm -rf pcsx2/GS/parallel-gs/Granite/third_party/volk
    cp -r ${volk} pcsx2/GS/parallel-gs/Granite/third_party/volk
    chmod -R u+w pcsx2/GS/parallel-gs/Granite/third_party/volk

    mkdir -p pcsx2/GS/parallel-gs/Granite/third_party/khronos
    rm -rf pcsx2/GS/parallel-gs/Granite/third_party/khronos/vulkan-headers
    cp -r ${vulkanHeaders} pcsx2/GS/parallel-gs/Granite/third_party/khronos/vulkan-headers
    chmod -R u+w pcsx2/GS/parallel-gs/Granite/third_party/khronos/vulkan-headers
  '';

  passthru = builtins.removeAttrs (old.passthru or { }) [ "updateScript" ] // {
    inherit
      parallelGs
      granite
      volk
      vulkanHeaders
      ;
  };

  meta = (old.meta or { }) // {
    description = "PlayStation 2 emulator with paraLLEl-GS and analog TV emulation";
    longDescription = ''
      PCSX2 patched with the experimental paraLLEl-GS renderer and its analog
      signal emulation. Selecting the paraLLEl-GS renderer exposes Composite,
      S-Video and Component cable simulation, NTSC/PAL decoding, aperture
      grille, phosphor bloom, scanline breathing and 480i scanout.
    '';
    license = (old.meta.license or [ ]) ++ [
      lib.licenses.mit
      lib.licenses.asl20
    ];
  };
})
