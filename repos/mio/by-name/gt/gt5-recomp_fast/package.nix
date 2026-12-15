{
  lib,
  stdenvNoCC,
  makeWrapper,
  gt5-recomp,
  ffmpeg,
  vulkan-loader,
}:

# Same binary and game data as gt5-recomp, with race-oriented defaults that cut
# CPU work on the RSX walker (the usual bottleneck on Linux Vulkan). Shares the
# normal gt5-recomp XDG data dir so saves and the shader cache carry over.
#
# Defaults (overridable via the environment):
#   - diag off: GCM_DRAIN_STAT, PAD_TRACE
#   - no rear-view / bumper mirror pass: PS3_NO_MIRROR
#   - fewer AI cars: PS3_RACE_CARS=6
#   - no cockpit interiors: PS3_NO_INTERIOR
#   - auto detail governor: GT5_AUTO_DETAIL
stdenvNoCC.mkDerivation {
  pname = "gt5-recomp_fast";
  inherit (gt5-recomp) version;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin"
    cat > "$out/bin/gt5-recomp_fast" <<'LAUNCHER'
    #!${stdenvNoCC.shell}
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/gt5-recomp"
    mkdir -p "$data/hdd0" "$data/hdd1" "$data/logs" "$data/shadercache"
    export PS3_VFS_ROOT="${gt5-recomp}/share/gt5-recomp/vfs"
    export PS3_HDD0_ROOT="$data/hdd0"
    export PS3_HDD1_ROOT="$data/hdd1"
    export PS3_DEV_FLASH="$data/dev_flash"
    export PS3_TITLE="Gran Turismo 5 (recomp ${gt5-recomp.version} fast)"
    export PS3_VERBOSE="''${PS3_VERBOSE:-0}"
    export SPU_DMA_REPEAT_SECS="''${SPU_DMA_REPEAT_SECS:-100000}"
    export SPURS_EXTRA_SPUS="''${SPURS_EXTRA_SPUS:-2}"
    export GCM_PARK_GRACE_MS="''${GCM_PARK_GRACE_MS:-600000}"
    export GCM_DRAIN_STAT="''${GCM_DRAIN_STAT:-0}"
    export PAD_TRACE="''${PAD_TRACE:-0}"
    export PAD_BACKGROUND="''${PAD_BACKGROUND:-1}"
    export PS3_NO_MIRROR="''${PS3_NO_MIRROR:-1}"
    export PS3_RACE_CARS="''${PS3_RACE_CARS:-6}"
    export PS3_NO_INTERIOR="''${PS3_NO_INTERIOR:-1}"
    export GT5_AUTO_DETAIL="''${GT5_AUTO_DETAIL:-1}"
    ${lib.optionalString stdenvNoCC.hostPlatform.isLinux ''
      export PS3RECOMP_VK_WINDOW="''${PS3RECOMP_VK_WINDOW:-1}"
      export PS3RECOMP_VK_GUEST_PROGRAMS="''${PS3RECOMP_VK_GUEST_PROGRAMS:-1}"
      export PS3RECOMP_SPIRV_CACHE="''${PS3RECOMP_SPIRV_CACHE:-$data/shadercache}"
      export VK_DRAW_BATCH="''${VK_DRAW_BATCH:-1}"
      export VK_DRAW_BATCH_MAX="''${VK_DRAW_BATCH_MAX:-2048}"
      export VK_SHADER_ASSIST_MS="''${VK_SHADER_ASSIST_MS:-500}"
      export VK_IMAGE_POOL_MB="''${VK_IMAGE_POOL_MB:-512}"
      export PS3RECOMP_VK_NO_READBACK="''${PS3RECOMP_VK_NO_READBACK:-1}"
      export PS3RECOMP_VK_ASYNC_SHADERS="''${PS3RECOMP_VK_ASYNC_SHADERS:-1}"
      export VK_IMAGE_POOL="''${VK_IMAGE_POOL:-1}"
    ''}
    cd "$data"
    exec "${gt5-recomp}/libexec/gt5" "${gt5-recomp}/share/gt5-recomp/EBOOT.elf" "$@"
    LAUNCHER
    chmod +x "$out/bin/gt5-recomp_fast"
    wrapProgram "$out/bin/gt5-recomp_fast" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath ([ ffmpeg ] ++ lib.optional stdenvNoCC.hostPlatform.isLinux vulkan-loader)
      } \
      --prefix DYLD_LIBRARY_PATH : ${lib.makeLibraryPath [ ffmpeg ]}

    runHook postInstall
  '';

  passthru = {
    inherit (gt5-recomp.passthru) gameFiles;
    updateScript = null;
  };

  meta = gt5-recomp.meta // {
    description = "Gran Turismo 5 recomp with faster race defaults (fewer cars, no mirror/interiors, auto detail)";
    mainProgram = "gt5-recomp_fast";
  };
}
