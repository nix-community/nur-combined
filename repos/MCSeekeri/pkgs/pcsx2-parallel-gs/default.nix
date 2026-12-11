{
  lib,
  pcsx2,
  fetchgit,
  git,
}:

let
  parallelGs = fetchgit {
    url = "https://github.com/Arntzen-Software/parallel-gs";
    rev = "cc6184af7e0c03da603045ca371ffa5dae9b0655";
    fetchSubmodules = false;
    hash = "sha256-HnLfsULrcyhptio1bt6q5jEWzc8AWTbuakrlyxrbfYU=";
  };

  granite = fetchgit {
    url = "https://github.com/Themaister/Granite";
    rev = "16e7395f6a4858c1783dbf6f521f90b9d5f82ac5";
    fetchSubmodules = false;
    hash = "sha256-chMYcXPqCAlmJ47QrpbcPN/XTMRt/0/BX/s7hH+wjQs=";
  };

  volk = fetchgit {
    url = "https://github.com/zeux/volk";
    rev = "47cddf7ed97b94118a08aacb548a411188e016cc";
    fetchSubmodules = false;
    hash = "sha256-46z0o6AnID2RGZn0jJTmEwZW/S0kP5TFb2bR5PfqEuw=";
  };

  vulkanHeaders = fetchgit {
    url = "https://github.com/KhronosGroup/Vulkan-Headers";
    rev = "11d6898377797e07dbd543aaaa367e4465074597";
    fetchSubmodules = false;
    hash = "sha256-SrfDWSp7DmGHT+fM09gry9L4x6BDWxoUi3Qtbi1qg2I=";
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
