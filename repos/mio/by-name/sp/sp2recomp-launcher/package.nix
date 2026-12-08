# The playable application for the recompiled Splatoon 2: the runtime that
# sp2recomp compiles during its `nix build`, wrapped with the upstream release's
# shader tools, the prebuilt shader cache, the game data, and a launcher that
# seeds writable user state. sp2recomp itself only performs the recompilation.
{
  lib,
  stdenv,
  alsa-lib,
  coreutils,
  dejavu_fonts,
  dotnetCorePackages,
  libpulseaudio,
  moltenvk,
  sdl3,
  spirv-tools,
  sp2recomp,
  unzip,
  vulkan-loader,
}:

let
  inherit (sp2recomp)
    compiled
    gameData
    generated
    nativeShaderCache
    releaseArchive
    version
    ;
  buildIsDarwin = stdenv.buildPlatform.isDarwin;
  buildIsLinux = stdenv.buildPlatform.isLinux;
  vkIcdLine = lib.optionalString buildIsDarwin (
    "export VK_ICD_FILENAMES='${moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json'; export VK_DRIVER_FILES=\"$VK_ICD_FILENAMES\""
  );
in
stdenv.mkDerivation {
  pname = "sp2recomp-launcher";
  inherit version;

  nativeBuildInputs = [ unzip ];

  dontConfigure = true;
  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    app="$out/share/sp2recomp"
    mkdir -p "$app" "$out/bin"
    unzip -q ${releaseArchive} -d "$TMPDIR/release"
    release="$TMPDIR/release/sp2recomp-v${version}-Windows-x64"
    install -Dm644 "$release/runtime-LICENSE.txt" "$app/runtime-LICENSE.txt"
    cp -a "$release/licenses" "$app/licenses"

    # Only the portable half of the release's shader tools is installed: the managed .NET assemblies,
    # which run on any host through the nixpkgs .NET SDK (`SP2_DOTNET`). The rest of that bundle is a
    # win-x64 private .NET runtime with its PE host binaries, `spirv-val.exe` and the manifest that
    # describes them; the native runtime validates through the nixpkgs `spirv-tools` (`SP2_SPIRV_VAL`)
    # instead, so those files could never run on Darwin or Linux and are dropped.
    mkdir -p "$app/tools"
    cp -a "$release/tools/shader-compiler" "$app/tools/shader-compiler"
    rm -rf "$app/tools/shader-compiler/runtime" "$app/tools/shader-compiler/bundled-runtime.json"
    find "$app/tools/shader-compiler" -name '*.exe' -delete
    for file in spirv_harness.dll spirv_harness.deps.json spirv_harness.runtimeconfig.json \
      Ryujinx.Graphics.Shader.dll Spv.Generator.dll; do
      test -f "$app/tools/shader-compiler/$file"
    done
    test -z "$(find "$app/tools/shader-compiler" -name '*.exe')"

    install -Dm644 "${generated}/modules.json" "$app/modules.json"

    mkdir -p "$app/game"
    cp -a "${generated}/analysis" "$app/game/analysis"
    cp -a "${gameData}/extract" "$app/game/extract"

    mkdir -p "$app/native" "$app/game/shader-cache"
    install -Dm755 "${compiled}/bin/sp2recomp" "$app/native/sp2recomp"
    # The runtime reads its shared UI font from data root; NX_SHARED_FONT points the wrapper here.
    install -Dm644 ${dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf "$app/game/fonts/shared.ttf"
    # The bundled cache is only the device-neutral part: SPIR-V keyed by the guest shader hash, which needs
    # no Vulkan device to build. A per-device pipeline cache (`pipelines_<vendor>_<device>.bin`) is never
    # bundled, since it only matches the GPU that wrote it; the runtime keeps those in the user state
    # directory and discards one that belongs to another GPU.
    cp -a "${nativeShaderCache}/." "$app/game/shader-cache/"
    test -z "$(find "$app/game/shader-cache" -name 'pipelines_*.bin')"

    # One wrapper for both hosts: the runtime binary is native (Mach-O or ELF), so there is no Wine indirection.
    cat > "$out/bin/sp2recomp" <<'SCRIPT'
    #!@SHELL@
    set -eu
    app='@APP@'
    state="''${SP2_RECOMP_STATE_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/sp2recomp}"
    mkdir -p "$state/cache" "$state/saves" "$state/logs"
    for item in analysis extract; do
      if [ ! -e "$state/$item" ] && [ ! -L "$state/$item" ]; then
        ln -s "$app/game/$item" "$state/$item"
      fi
    done
    if [ -d "$app/game/shader-cache/spirv" ] && [ ! -d "$state/cache/spirv" ]; then
      staging="$state/cache/.spirv-staging"
      ${coreutils}/bin/rm -rf -- "$staging"
      ${coreutils}/bin/mkdir -p "$staging"
      ${coreutils}/bin/cp -a "$app/game/shader-cache/spirv/." "$staging/"
      ${coreutils}/bin/chmod -R u+w "$staging"
      ${coreutils}/bin/mv "$staging" "$state/cache/spirv"
    fi
    if [ "$#" -eq 1 ] && [ "$1" = "--compile-shaders-only" ]; then
      default_data="$app/game"
    else
      default_data="$state"
    fi
    export NX_DATA_ROOT="''${NX_DATA_ROOT:-$default_data}"
    export RECOMPLAUNCHER_DATA="''${RECOMPLAUNCHER_DATA:-$state}"
    export NX_SHADER_COMPILER_ROOT="''${NX_SHADER_COMPILER_ROOT:-$app/tools/shader-compiler}"
    export NX_SHARED_FONT="''${NX_SHARED_FONT:-$app/game/fonts/shared.ttf}"
    export SP2_DOTNET='${dotnetCorePackages.sdk_10_0}/bin/dotnet'
    export SP2_SPIRV_VAL='${spirv-tools}/bin/spirv-val'
    export DYLD_LIBRARY_PATH='${
      lib.optionalString buildIsDarwin (
        lib.makeLibraryPath [
          sdl3
          vulkan-loader
          moltenvk
        ]
      )
    }'"''${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
    export LD_LIBRARY_PATH='${
      lib.optionalString buildIsLinux (
        lib.makeLibraryPath [
          sdl3
          vulkan-loader
          alsa-lib
          libpulseaudio
        ]
      )
    }'"''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    ${vkIcdLine}
    exec "$app/native/sp2recomp" "$@"
    SCRIPT
    substituteInPlace "$out/bin/sp2recomp" \
      --replace-fail '@SHELL@' '${stdenv.shell}' \
      --replace-fail '@APP@' "$app"
    chmod +x "$out/bin/sp2recomp"

    runHook postInstall
  '';

  passthru = {
    inherit sp2recomp;
    inherit (sp2recomp) updateScript;
  };

  meta = {
    description = "Launcher for the recompiled Splatoon 2 v5.5.2";
    longDescription = ''
      Packages the runtime that `sp2recomp` recompiles during its `nix build`
      into the playable application: the upstream shader tools and licenses, the
      prebuilt 27,530-shader cache, the game data from the dump, and a wrapper
      that seeds `$XDG_DATA_HOME/sp2recomp` (or `SP2_RECOMP_STATE_DIR`) with
      writable caches, saves and logs on first launch. `sp2recomp
      --compile-shaders-only` verifies or fills the shader cache without
      starting the game. Linux runs need a Vulkan 1.3 driver; the wrapper puts
      SDL3 and the Vulkan loader on the library path.
    '';
    homepage = "https://github.com/bangmcpe3321/sp2recomp";
    license = lib.licenses.mit;
    mainProgram = "sp2recomp";
    platforms = [
      "x86_64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    sourceProvenance = [
      lib.sourceTypes.fromSource
      lib.sourceTypes.binaryNativeCode
    ];
  };
}
