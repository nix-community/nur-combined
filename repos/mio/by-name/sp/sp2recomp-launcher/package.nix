# Game-free native launcher for Splatoon 2 v5.5.2 (sp2recomp): packages the
# portable upstream shader-translator assemblies, licenses, shared UI font, and
# the host wrapper that seeds writable user state and configures the native
# Vulkan/SDL3 runtime. Contains no game dump, extracted assets, or recompiled
# game code; `sp2recomp` builds the full playable game on top of this launcher.
{
  lib,
  stdenv,
  alsa-lib,
  coreutils,
  curl,
  dejavu_fonts,
  dotnetCorePackages,
  fetchFromGitHub,
  fetchurl,
  gnused,
  jq,
  libpulseaudio,
  moltenvk,
  nix,
  nix-update,
  python3,
  sdl3,
  spirv-tools,
  vulkan-loader,
  writeShellApplication,
}:

let
  version = "1.0.7";
  buildIsDarwin = stdenv.buildPlatform.isDarwin;
  buildIsLinux = stdenv.buildPlatform.isLinux;

  src = fetchFromGitHub {
    owner = "bangmcpe3321";
    repo = "sp2recomp";
    tag = "v${version}";
    hash = "sha256-6WUqTAZdvZ+1pmnYkw8Q0u1+8wzyWBFPTBun83WlsuU=";
  };

  releaseArchive = fetchurl {
    url = "https://github.com/bangmcpe3321/sp2recomp/releases/download/v${version}/sp2recomp-v${version}-Windows-x64.zip";
    hash = "sha256-l184v2Ipvfq+Enn2rKwMmb4SB9SMiiOGuSdWp71tbSY=";
  };

  vkIcdLine = lib.optionalString buildIsDarwin (
    "export VK_ICD_FILENAMES='${moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json'; export VK_DRIVER_FILES=\"$VK_ICD_FILENAMES\""
  );
in
stdenv.mkDerivation {
  pname = "sp2recomp-launcher";
  inherit version;

  nativeBuildInputs = [ python3 ];

  dontConfigure = true;
  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    share="$out/share/sp2recomp-launcher"
    mkdir -p "$share/tools" "$share/fonts" "$out/bin"

    # Upstream's zip uses backslashes in its member names, which unzip
    # extracts as literal filename characters. Read only the needed entries
    # with Python and normalise the separators.
    ${python3}/bin/python3 - ${releaseArchive} "$TMPDIR/release" "$version" <<'PY'
    import pathlib, shutil, sys, zipfile
    archive, dest, version = sys.argv[1:4]
    prefix = f"sp2recomp-v{version}-Windows-x64/"
    wanted = (prefix + "licenses/", prefix + "tools/shader-compiler/")
    with zipfile.ZipFile(archive) as z:
        for info in z.infolist():
            name = info.filename.replace("\\", "/")
            if not name.startswith(prefix):
                continue
            rel = name[len(prefix):]
            if rel != "LICENSE" and not name.startswith(wanted):
                continue
            out = pathlib.Path(dest) / name
            if name.endswith("/"):
                out.mkdir(parents=True, exist_ok=True)
                continue
            out.parent.mkdir(parents=True, exist_ok=True)
            with z.open(info) as src, open(out, "wb") as dst:
                shutil.copyfileobj(src, dst)
    PY
    release="$TMPDIR/release/sp2recomp-v${version}-Windows-x64"
    install -Dm644 "$release/LICENSE" "$share/LICENSE"
    cp -a "$release/licenses" "$share/licenses"

    # Only the portable half of the release's shader tools is installed: the managed .NET assemblies,
    # which run on any host through the nixpkgs .NET SDK (`SP2_DOTNET`). The rest of that bundle is a
    # win-x64 private .NET runtime with its PE host binaries, `spirv-val.exe` and the manifest that
    # describes them; the native runtime validates through the nixpkgs `spirv-tools` (`SP2_SPIRV_VAL`)
    # instead, so those files could never run on Darwin or Linux and are dropped.
    cp -a "$release/tools/shader-compiler" "$share/tools/shader-compiler"
    rm -rf "$share/tools/shader-compiler/runtime" "$share/tools/shader-compiler/bundled-runtime.json"
    find "$share/tools/shader-compiler" -name '*.exe' -delete
    for file in spirv_harness.dll spirv_harness.deps.json spirv_harness.runtimeconfig.json \
      Ryujinx.Graphics.Shader.dll Spv.Generator.dll; do
      test -f "$share/tools/shader-compiler/$file"
    done
    test -z "$(find "$share/tools/shader-compiler" -name '*.exe')"

    # The runtime reads its shared UI font via NX_SHARED_FONT.
    install -Dm644 ${dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf "$share/fonts/shared.ttf"

    # One host wrapper for both Darwin and Linux: seeds writable user state, configures the native
    # Vulkan/SDL3 library path and shader translator environment, and execs the native runtime.
    cat > "$out/bin/sp2recomp-launcher" <<'SCRIPT'
    #!@SHELL@
    set -eu
    share='@SHARE@'
    game="''${SP2_RECOMP_GAME_DIR:-}"
    state="''${SP2_RECOMP_STATE_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/sp2recomp}"
    runtime="''${SP2_RECOMP_RUNTIME:-}"
    if [ -z "$runtime" ] && [ -n "$game" ] && [ -x "$game/../native/sp2recomp" ]; then
      runtime="$game/../native/sp2recomp"
    elif [ -z "$runtime" ] && [ -x "$state/native/sp2recomp" ]; then
      runtime="$state/native/sp2recomp"
    fi

    if [ -z "$runtime" ] && [ "$#" -eq 1 ] && { [ "$1" = "--help" ] || [ "$1" = "-h" ]; }; then
      cat <<'USAGE'
    usage: sp2recomp-launcher [--compile-shaders-only]

    Native host launcher for Splatoon 2 v5.5.2 (sp2recomp) without bundled game assets.

    Environment variables:
      SP2_RECOMP_RUNTIME    Path to the compiled native sp2recomp binary
                            (default: $SP2_RECOMP_GAME_DIR/../native/sp2recomp or $SP2_RECOMP_STATE_DIR/native/sp2recomp)
      SP2_RECOMP_GAME_DIR   Directory containing extracted game data (analysis/, extract/, optional shader-cache/spirv/)
      SP2_RECOMP_STATE_DIR  Writable user state directory (default: ''${XDG_DATA_HOME:-$HOME/.local/share}/sp2recomp)

    For the complete package with recompiled game code and extracted assets, run `sp2recomp`.
    USAGE
      exit 0
    fi

    if [ -z "$runtime" ] || [ ! -x "$runtime" ]; then
      echo "sp2recomp-launcher: native runtime not found." >&2
      echo "Set SP2_RECOMP_RUNTIME (and SP2_RECOMP_GAME_DIR or NX_DATA_ROOT), or run the full 'sp2recomp' package." >&2
      exit 1
    fi

    ${coreutils}/bin/mkdir -p "$state/cache" "$state/saves" "$state/logs"
    if [ -n "$game" ]; then
      for item in analysis extract; do
        if [ -e "$game/$item" ]; then
          if [ -L "$state/$item" ]; then
            ${coreutils}/bin/ln -sfn "$game/$item" "$state/$item"
          elif [ ! -e "$state/$item" ]; then
            ${coreutils}/bin/ln -s "$game/$item" "$state/$item"
          fi
        fi
      done
      if [ -d "$game/shader-cache/spirv" ] && [ ! -d "$state/cache/spirv" ]; then
        staging="$state/cache/.spirv-staging"
        ${coreutils}/bin/rm -rf -- "$staging"
        ${coreutils}/bin/mkdir -p "$staging"
        ${coreutils}/bin/cp -a "$game/shader-cache/spirv/." "$staging/"
        ${coreutils}/bin/chmod -R u+w "$staging"
        ${coreutils}/bin/mv "$staging" "$state/cache/spirv"
      fi
    fi

    if [ "$#" -eq 1 ] && [ "$1" = "--compile-shaders-only" ] && [ -n "$game" ]; then
      default_data="$game"
    else
      default_data="$state"
    fi

    export NX_DATA_ROOT="''${NX_DATA_ROOT:-$default_data}"
    export RECOMPLAUNCHER_DATA="''${RECOMPLAUNCHER_DATA:-$state}"
    export NX_SHADER_COMPILER_ROOT="''${NX_SHADER_COMPILER_ROOT:-$share/tools/shader-compiler}"
    export NX_SHARED_FONT="''${NX_SHARED_FONT:-$share/fonts/shared.ttf}"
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
    exec "$runtime" "$@"
    SCRIPT
    substituteInPlace "$out/bin/sp2recomp-launcher" \
      --replace-fail '@SHELL@' '${stdenv.shell}' \
      --replace-fail '@SHARE@' "$share"
    chmod +x "$out/bin/sp2recomp-launcher"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"

    # Standalone --help works without any game assets present.
    "$out/bin/sp2recomp-launcher" --help | grep -q "SP2_RECOMP_RUNTIME"

    # Standalone launch without a runtime fails with a clear guidance message.
    if SP2_RECOMP_STATE_DIR="$TMPDIR/empty-state" "$out/bin/sp2recomp-launcher" 2>"$TMPDIR/err"; then
      echo "Expected sp2recomp-launcher to fail without a runtime" >&2
      exit 1
    fi
    grep -q "native runtime not found" "$TMPDIR/err"

    # With a game dir and runtime provided, the launcher seeds user state and exports the host environment.
    mkdir -p "$TMPDIR/mock-game/analysis" "$TMPDIR/mock-game/extract" "$TMPDIR/mock-game/shader-cache/spirv/runtime"
    printf 'ok' > "$TMPDIR/mock-game/shader-cache/spirv/runtime/test.spv"
    cat > "$TMPDIR/mock-runtime" <<'EOF'
    #!${stdenv.shell}
    set -eu
    test -d "$NX_DATA_ROOT/analysis"
    test -d "$NX_DATA_ROOT/extract"
    test -f "$RECOMPLAUNCHER_DATA/cache/spirv/runtime/test.spv"
    test -w "$RECOMPLAUNCHER_DATA/cache/spirv/runtime/test.spv"
    test -f "$NX_SHADER_COMPILER_ROOT/spirv_harness.dll"
    test -f "$NX_SHARED_FONT"
    test -x "$SP2_DOTNET"
    test -x "$SP2_SPIRV_VAL"
    EOF
    chmod +x "$TMPDIR/mock-runtime"
    SP2_RECOMP_GAME_DIR="$TMPDIR/mock-game" \
    SP2_RECOMP_RUNTIME="$TMPDIR/mock-runtime" \
    SP2_RECOMP_STATE_DIR="$TMPDIR/seeded-state" \
      "$out/bin/sp2recomp-launcher"

    runHook postInstallCheck
  '';

  passthru = {
    inherit src releaseArchive;
    updateScript = writeShellApplication {
      name = "update-sp2recomp-launcher";
      runtimeInputs = [
        coreutils
        curl
        gnused
        jq
        nix
        nix-update
      ];
      text = ''
        tag=$(${curl}/bin/curl -fsSL https://github.com/bangmcpe3321/sp2recomp/releases.atom \
          | ${gnused}/bin/sed -nE 's|^[[:space:]]*<title>(v[0-9.]+)</title>[[:space:]]*$|\1|p' \
          | ${coreutils}/bin/head -n 1)
        version="''${tag#v}"
        asset="https://github.com/bangmcpe3321/sp2recomp/releases/download/$tag/sp2recomp-v$version-Windows-x64.zip"
        hash=$(${nix}/bin/nix-prefetch-url --type sha256 "$asset")
        sri=$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$hash")
        ${nix-update}/bin/nix-update --flake --version "$version" \
          --version-regex '^v([0-9.]+)$' sp2recomp-launcher "$@"
        ${gnused}/bin/sed -i \
          '/Windows-x64\.zip/{n;s|hash = "sha256-[^"]*";|hash = "'"$sri"'";|;}' \
          by-name/sp/sp2recomp-launcher/package.nix
      '';
    };
  };

  meta = {
    description = "Native host launcher and portable shader tools for Splatoon 2 v5.5.2 (sp2recomp)";
    longDescription = ''
      Game-free native launcher for `sp2recomp`: bundles only the portable
      managed .NET shader-translator assemblies, licenses, shared UI font, and
      the wrapper script that seeds `$XDG_DATA_HOME/sp2recomp` (or
      `SP2_RECOMP_STATE_DIR`) and configures SDL3, Vulkan, .NET, and
      `spirv-val`. Contains no game dump, extracted assets, or recompiled game
      code; `sp2recomp` packages the full playable game using this launcher.
    '';
    homepage = "https://github.com/bangmcpe3321/sp2recomp";
    license = lib.licenses.gpl3Only;
    mainProgram = "sp2recomp-launcher";
    platforms = [
      "x86_64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    sourceProvenance = [
      lib.sourceTypes.fromSource
      lib.sourceTypes.binaryBytecode
    ];
  };
}
