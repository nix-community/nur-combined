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
    rev = "3bd953fbc67a40198d5616b846f718d67a90c1a1";
    fetchSubmodules = false;
    hash = "sha256-T1bEpxQVB6h9GwJMo4+hINqF45llnOEdFmza5VlT12I=";
  };

  volk = fetchgit {
    url = "https://github.com/zeux/volk";
    rev = "74227e5643a11e91c2c804c1fb06bbd3ce8b7ebe";
    fetchSubmodules = false;
    hash = "sha256-tWOw11QyxRaFzSixGMVTrrnibwFf86caFBy93RMFstU=";
  };

  vulkanHeaders = fetchgit {
    url = "https://github.com/KhronosGroup/Vulkan-Headers";
    rev = "27673755cc88467e5d201001df7152475275a97f";
    fetchSubmodules = false;
    hash = "sha256-BZpQc54/S0fggVLk0MkmitzpgbYHWSCOZ3OHDOPB6JE=";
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
