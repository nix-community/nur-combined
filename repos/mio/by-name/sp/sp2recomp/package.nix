{
  lib,
  stdenv,
  curl,
  fetchFromGitHub,
  fetchurl,
  fetchzip,
  gnused,
  jq,
  nix,
  nix-update,
  nstool,
  python3,
  python3Packages,
  sp2,
  unzip,
  vulkan-headers,
  writeShellApplication,
  gameDump ? sp2,
  baseGame ? "${gameDump}/Splatoon 2 [0100F8F0000A2000][v0] (3.12 GB).nsz",
  updateGame ? "${gameDump}/Splatoon 2 [0100F8F0000A2800][v3342336] (2.97 GB).nsz",
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
  wineExe ? null,
}:

let
  version = "1.0.5";
  llvmMingwVersion = 20261202;
  llvmMingwDarwinHash = "sha256-2JdwyAmtJ05nohOCjPPXhg8dSCwjjmCIZSXYLhE0eA0=";
  releaseArchive = fetchurl {
    url = "https://github.com/bangmcpe3321/sp2recomp/releases/download/v${version}/sp2recomp-v${version}-Windows-x64.zip";
    hash = "sha256-fefnxFZ60p6WfVy1pfOqMXdAj/KaRDO/XLiy9bQzs7k=";
  };

  pythonEnv = python3.withPackages (packages: [
    packages.capstone
    packages.lz4
  ]);

  nsz = python3Packages.nsz.override { withGUI = false; };

  src = fetchFromGitHub {
    owner = "bangmcpe3321";
    repo = "sp2recomp";
    tag = "v${version}";
    hash = "sha256-/xyCZ1CpIdE9NhSb2kq596W90JHZnk5YN97hPwuErw4=";
  };

  llvmMingw =
    assert lib.assertMsg (
      stdenv.buildPlatform.isDarwin || stdenv.buildPlatform.system == "x86_64-linux"
    ) "sp2recomp supports x86_64 Linux and Darwin builders";
    fetchzip {
      url =
        if stdenv.buildPlatform.isDarwin then
          "https://github.com/mstorsjo/llvm-mingw/releases/download/${toString llvmMingwVersion}/llvm-mingw-${toString llvmMingwVersion}-ucrt-macos-universal.tar.xz"
        else
          "https://github.com/mstorsjo/llvm-mingw/releases/download/${toString llvmMingwVersion}/llvm-mingw-${toString llvmMingwVersion}-ucrt-ubuntu-22.04-x86_64.tar.xz";
      hash =
        if stdenv.buildPlatform.isDarwin then
          llvmMingwDarwinHash
        else
          "sha256-2IJZQLuWDLJTMAcXKt75R5jBMKOE/5s7a0aob9q4uoc=";
    };

  gameData = stdenv.mkDerivation {
    pname = "sp2recomp-game-data";
    inherit version;

    nativeBuildInputs = [
      pythonEnv
      nsz
      nstool
    ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME/.switch"

      keys_dir=${keys}
      if [ -f "$keys_dir/prod.keys" ]; then
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir/prod.keys" > "$TMPDIR/prod.keys"
        if [ -f "$keys_dir/title.keys" ]; then
          cp "$keys_dir/title.keys" "$HOME/.switch/title.keys"
          cp "$keys_dir/title.keys" "$TMPDIR/title.keys"
        else
          touch "$HOME/.switch/title.keys"
          touch "$TMPDIR/title.keys"
        fi
      else
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir" > "$TMPDIR/prod.keys"
        touch "$HOME/.switch/title.keys"
        touch "$TMPDIR/title.keys"
      fi
      test -s "$TMPDIR/prod.keys"

      ${pythonEnv}/bin/python ${./extract-dump.py} \
        --base "${baseGame}" \
        --update "${updateGame}" \
        --keys "$TMPDIR/prod.keys" \
        --title-keys "$TMPDIR/title.keys" \
        --out "$PWD/game"

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a game/extract "$out/extract"
      cp game/dump.json "$out/dump.json"
      runHook postInstall
    '';
  };

  generated = stdenv.mkDerivation {
    pname = "sp2recomp-generated";
    inherit version;

    nativeBuildInputs = [ pythonEnv ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild

      cp -r ${src}/v552 "$PWD/v552"
      chmod -R u+w "$PWD/v552"
      substituteInPlace "$PWD/v552/patch_resolution.py" \
        --replace-fail \
          "/mnt/d/nintendo/hactool-1.4.0-win/s2_update_v552/exefs/main" \
          "${gameData}/extract/exefs/main" \
        --replace-fail \
          "/mnt/c/sp2stage/sp2-v552-dev/private/analysis/main.bin" \
          "$PWD/private/analysis/main.bin"

      mkdir -p "$PWD/private"
      cd "$PWD/v552"
      export SP2_V552_EXEFS="${gameData}/extract/exefs"
      export SP2_V552_DATA="$OLDPWD/private"
      ${pythonEnv}/bin/python generate.py

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a gen "$out/gen"
      cp -a "$OLDPWD/private/analysis" "$out/analysis"
      cp "$OLDPWD/modules.json" "$out/modules.json"
      runHook postInstall
    '';
  };

  compiled = stdenv.mkDerivation {
    pname = "sp2recomp-executable";
    inherit version;

    nativeBuildInputs = [ pythonEnv ];

    dontConfigure = true;
    dontUnpack = true;
    enableParallelBuilding = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME/vkheaders"
      ln -s ${llvmMingw} "$HOME/llvm-mingw"
      ln -s ${vulkan-headers}/include "$HOME/vkheaders/include"

      cp -r ${src}/v552 "$PWD/v552"
      chmod -R u+w "$PWD/v552"
      substituteInPlace "$PWD/v552/patch_resolution.py" \
        --replace-fail \
          "/mnt/d/nintendo/hactool-1.4.0-win/s2_update_v552/exefs/main" \
          "${gameData}/extract/exefs/main" \
        --replace-fail \
          "/mnt/c/sp2stage/sp2-v552-dev/private/analysis/main.bin" \
          "$PWD/private/analysis/main.bin"
      cp -a "${generated}/gen" "$PWD/v552/gen"
      program_id=$(${pythonEnv}/bin/python -c 'import json; print(hex(json.load(open("${gameData}/dump.json"))["base_title_id"]))')
      substituteInPlace "$PWD/v552/runtime/src/game_sp2.cpp" \
        --replace-fail '0x01003BC0000A0000ull' "''${program_id}ull"
      cd "$PWD/v552"

      mkdir -p "$OLDPWD/private"
      cp -a "${generated}/analysis" "$OLDPWD/private/analysis"
      export SP2_V552_EXEFS="${gameData}/extract/exefs"
      export SP2_V552_DATA="$OLDPWD/private"
      ${pythonEnv}/bin/python build.py --jobs "$NIX_BUILD_CORES"

      runHook postBuild
    '';

    doCheck = true;
    checkPhase = ''
      runHook preCheck
      ${pythonEnv}/bin/python -c 'import os; from pathlib import Path; exe=Path("sp2-v552.exe"); assert exe.is_file(); assert os.path.getsize(exe) > 100 * 1024 * 1024; stream=exe.open("rb"); assert stream.read(2) == b"MZ"; stream.close(); assert all((Path("gen") / name / "report.txt").is_file() for name in ("main", "sdk"))'
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      install -Dm755 sp2-v552.exe "$out/sp2-v552.exe"
      runHook postInstall
    '';
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "sp2recomp";
  inherit version;

  inherit src;

  nativeBuildInputs = [
    unzip
  ];

  dontConfigure = true;
  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    app="$out/share/sp2recomp"
    mkdir -p "$app" "$out/bin"
    unzip -q ${releaseArchive} -d "$TMPDIR/release"
    release="$TMPDIR/release/sp2recomp-v${version}-Windows-x64"
    install -Dm644 "$release/SDL3.dll" "$app/SDL3.dll"
    install -Dm644 "$release/libzstd.dll" "$app/libzstd.dll"
    install -Dm644 "$release/runtime-LICENSE.txt" "$app/runtime-LICENSE.txt"
    cp -a "$release/licenses" "$app/licenses"
    mkdir -p "$app/tools"
    cp -a "$release/tools/shader-compiler" "$app/tools/shader-compiler"
    install -Dm755 "${compiled}/sp2-v552.exe" "$app/sp2-v552.exe"
    install -Dm644 "${generated}/modules.json" "$app/modules.json"

    mkdir -p "$app/game"
    cp -a "${generated}/analysis" "$app/game/analysis"
    cp -a "${gameData}/extract" "$app/game/extract"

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

    runner="''${SP2_RECOMP_WINE:-@WINE@}"
    if [ -z "$runner" ]; then
      runner=$(command -v wine 2>/dev/null || command -v wine64 2>/dev/null || true)
    fi
    if [ -z "$runner" ]; then
      echo "sp2recomp: set SP2_RECOMP_WINE to a Wine executable" >&2
      exit 1
    fi

    wine_path() {
      local winpath='@WINEPATH@'
      if [ -n "$winpath" ] && [ -x "$winpath" ]; then
        "$winpath" -w "$1"
      elif command -v winepath >/dev/null 2>&1; then
        winepath -w "$1"
      else
        printf 'Z:%s\n' "''${1//\//\\}"
      fi
    }

    export NX_DATA_ROOT="$(wine_path "$state")"
    export RECOMPLAUNCHER_DATA="$(wine_path "$state")"
    export NX_SHADER_COMPILER_ROOT="$(wine_path "$app/tools/shader-compiler")"
    cd "$app"
    exec "$runner" "$app/sp2-v552.exe" "$@"
    SCRIPT
    substituteInPlace "$out/bin/sp2recomp" \
      --replace-fail '@SHELL@' '${stdenv.shell}' \
      --replace-fail '@APP@' "$app" \
      --replace-fail '@WINE@' '${lib.optionalString (wineExe != null) "${wineExe}/bin/wine"}' \
      --replace-fail '@WINEPATH@' '${lib.optionalString (wineExe != null) "${wineExe}/bin/winepath"}'
    chmod +x "$out/bin/sp2recomp"

    runHook postInstall
  '';

  passthru = {
    inherit
      src
      baseGame
      updateGame
      keys
      gameData
      generated
      compiled
      llvmMingw
      releaseArchive
      ;
    updateScript = writeShellApplication {
      name = "update-sp2recomp";
      runtimeInputs = [
        curl
        gnused
        jq
        nix
        nix-update
      ];
      text = ''
        tag=$(${curl}/bin/curl -fsSL https://api.github.com/repos/bangmcpe3321/sp2recomp/releases/latest \
          | ${jq}/bin/jq -r .tag_name)
        version="''${tag#v}"
        asset="https://github.com/bangmcpe3321/sp2recomp/releases/download/$tag/sp2recomp-v$version-Windows-x64.zip"
        hash=$(${nix}/bin/nix-prefetch-url --type sha256 "$asset")
        sri=$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$hash")
        ${nix-update}/bin/nix-update --flake --version "$version" \
          --version-regex '^v([0-9.]+)$' sp2recomp "$@"
        ${gnused}/bin/sed -i \
          's|sha256-fefnxFZ60p6WfVy1pfOqMXdAj/KaRDO/XLiy9bQzs7k=|'"$sri"'|' \
          by-name/sp/sp2recomp/package.nix
      '';
    };
  };

  meta = {
    description = "Build-time recompilation and Windows runtime for Splatoon 2 v5.5.2";
    longDescription = ''
      Runs the upstream v5.5.2 generator and LLVM-MinGW build during `nix build`.
      The default game input is the `sp2` package; override `gameDump`,
      `baseGame`, `updateGame`, or `keys` to use another matching dump. The
      generated executable is a Windows x64 PE and is launched through Wine by
      the `sp2recomp` wrapper.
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
})
