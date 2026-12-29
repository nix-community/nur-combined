{
  lib,
  fetchFromGitHub,
  makeWrapper,
  coreutils,
  pkg-config,
  python3,
  python3Packages,
  nstool,
  llvmPackages,
  gcc,
  sdl3,
  shaderc,
  vulkan-headers,
  vulkan-loader,
  moltenvk,
  zlib,
  dejavu_fonts,
  nix-update-script,
  snipperclips,
  gameDump ? snipperclips,
  baseGame ? "${gameDump}/Snipperclips Cut it out together [0100704000B3A000][v0] (0.95 GB).nsz",
  updateGame ? "${gameDump}/Snipperclips Cut it out together [0100704000B3A800][v65536] (0.56 GB).nsz",
  dlcGames ? [
    "${gameDump}/Snipperclips Cut it out together [DLC] [0100704000B3B001][v65536].nsp"
  ],
  defaultKeys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
  prodKeys ? "${defaultKeys}/prod.keys",
  titleKeys ? "${defaultKeys}/title.keys",
}:

let
  pname = "papercut-recomp";
  version = "0.2.8";
  stdenv = llvmPackages.stdenv;
  buildIsDarwin = stdenv.hostPlatform.isDarwin;
  sharedLibExt = if buildIsDarwin then ".dylib" else ".so";
  gameLibName = "pcgame${sharedLibExt}";

  src = fetchFromGitHub {
    owner = "rydof";
    repo = "PaperCutRecomp";
    tag = "v${version}";
    hash = "sha256-MAkAVpjtkYS5QK7bDvo8NRi4fRNzUfv1ESkix/4CZic=";
  };

  generatorPython = python3.withPackages (ps: [
    ps.capstone
    ps.lz4
    ps.unicorn
  ]);

  nsz = python3Packages.nsz.override { withGUI = false; };

  runtimeLibraries = [
    gcc.cc.lib
    sdl3
    shaderc
    vulkan-loader
    zlib
  ]
  ++ lib.optional buildIsDarwin moltenvk;

  runtimeLibPath = lib.makeLibraryPath (map lib.getLib runtimeLibraries);
  darwinRpathFlags = lib.concatMapStringsSep " " (p: "-Wl,-rpath,${p}") (
    lib.splitString ":" runtimeLibPath
  );

  gameData = stdenv.mkDerivation {
    pname = "${pname}-game-data";
    inherit version;

    nativeBuildInputs = [
      generatorPython
      nsz
      nstool
    ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME/.switch"

      test -f ${lib.escapeShellArg "${prodKeys}"} || {
        echo "Missing configured production keys file: " ${lib.escapeShellArg "${prodKeys}"} >&2
        exit 1
      }
      sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$//' \
        ${lib.escapeShellArg "${prodKeys}"} > "$TMPDIR/prod.keys"
      test -s "$TMPDIR/prod.keys" || {
        echo "Configured production keys file contains no keys" >&2
        exit 1
      }

      extract_args=(
        --base ${lib.escapeShellArg "${baseGame}"}
        --keys "$TMPDIR/prod.keys"
        --out "$PWD/extracted"
      )
      ${lib.optionalString (titleKeys != null) ''
        extract_args+=(--title-keys ${lib.escapeShellArg "${titleKeys}"})
      ''}
      ${lib.optionalString (updateGame != null) ''
        extract_args+=(--update ${lib.escapeShellArg "${updateGame}"})
      ''}
      ${lib.concatMapStringsSep "\n" (dlc: ''
        extract_args+=(--dlc ${lib.escapeShellArg "${dlc}"})
      '') dlcGames}

      ${generatorPython}/bin/python ${./extract-dump.py} "''${extract_args[@]}"

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a --reflink=auto extracted/exefs "$out/exefs"
      cp -a --reflink=auto extracted/romfs "$out/romfs"
      if [ -d extracted/aoc ]; then
        cp -a --reflink=auto extracted/aoc "$out/aoc"
      fi
      cp extracted/dump.json "$out/dump.json"
      runHook postInstall
    '';
  };

  # Lifted game library (`pcgame.so`), kept as its own derivation so runtime/wrapper
  # changes do not recompile all seven lifted Switch NSO modules.
  gameLib = stdenv.mkDerivation {
    pname = "${pname}-game-lib";
    inherit version src;

    patches = [
      ./x86-64-v3-and-nix.patch
      ./snipperclips-v110-and-aoc.patch
    ];

    nativeBuildInputs = [
      llvmPackages.lld
      coreutils
      generatorPython
    ];

    enableParallelBuilding = true;
    dontConfigure = true;
    makeFlags = [
      "PYTHON=${generatorPython}/bin/python"
    ];

    postPatch = ''
      mkdir -p extracted
      ln -s ${gameData}/exefs extracted/exefs
    '';

    buildPhase = ''
      runHook preBuild

      make $makeFlags gen
      make -j"$NIX_BUILD_CORES" $makeFlags pcgame

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 "build/${gameLibName}" "$out/${gameLibName}"
      install -Dm644 build/pcgame.abi "$out/pcgame.abi"
      runHook postInstall
    '';
  };
in
stdenv.mkDerivation {
  inherit pname version src;

  patches = [
    ./x86-64-v3-and-nix.patch
    ./snipperclips-v110-and-aoc.patch
    ./loader-weak-interpose.patch
    ./nix-store-game.patch
    ./launcher-ui-scale.patch
    ./aoc-startup.patch
    ./darwin-guest-map.patch
  ];

  nativeBuildInputs = [
    llvmPackages.lld
    makeWrapper
    coreutils
    pkg-config
    generatorPython
  ];

  buildInputs = runtimeLibraries ++ [
    vulkan-headers
  ];

  enableParallelBuilding = true;
  dontConfigure = true;
  makeFlags = [
    "PYTHON=${generatorPython}/bin/python"
    "LINUX_LDFLAGS=${if buildIsDarwin then darwinRpathFlags else "-Wl,-rpath,${runtimeLibPath}"}"
  ];

  buildPhase = ''
    runHook preBuild

    make -j"$NIX_BUILD_CORES" $makeFlags papercut
    ${generatorPython}/bin/python tools/make_icon.py build/papercut.png

    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck

    ${lib.optionalString buildIsDarwin ''
      # Upstream's macOS CI runs the import binding test, the host unit tests, and the
      # FS service test (which exercises AOC mounting).
      make $makeFlags test-hle-binding test-fs-service
      ${generatorPython}/bin/python scripts/run_tests.py --suite core_hle,gfx_audio,input_vfs
    ''}
    ${lib.optionalString (!buildIsDarwin) ''
      make $makeFlags test
    ''}

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    libexec="$out/libexec/${pname}"
    share="$out/share/${pname}"
    mkdir -p "$libexec" "$share/extracted" "$out/bin" \
      "$out/share/applications" "$out/share/icons/hicolor/256x256/apps"

    install -Dm755 build/papercut "$libexec/papercut"
    ln -s ${gameLib}/${gameLibName} "$libexec/${gameLibName}"
    ln -s ${gameLib}/pcgame.abi "$libexec/pcgame.abi"

    ln -s ${gameData}/exefs "$share/extracted/exefs"
    ln -s ${gameData}/romfs "$share/extracted/romfs"
    if [ -d ${gameData}/aoc ]; then
      ln -s ${gameData}/aoc "$share/extracted/aoc"
    fi

    aoc_base_id=$(${generatorPython}/bin/python -c 'import json; aoc = json.load(open("${gameData}/dump.json")).get("aoc") or []; print(aoc[0]["base_id"] if aoc else "")')

    cat > "$out/bin/${pname}" <<EOF
    #!/bin/sh
    set -eu
    data="\''${PAPERCUT_DATA_ROOT:-\''${XDG_DATA_HOME:-\$HOME/.local/share}/${pname}}"
    mkdir -p "\$data/save" "\$data/cache"
    export PAPERCUT_DATA_ROOT="\$data"
    export PAPERCUT_INI="\''${PAPERCUT_INI:-\$data/papercut.ini}"
    export PAPERCUT_SAVE_DIR="\''${PAPERCUT_SAVE_DIR:-\$data/save}"
    export PAPERCUT_CACHE_DIR="\''${PAPERCUT_CACHE_DIR:-\$data/cache}"
    export PAPERCUT_NVN_UI="\''${PAPERCUT_NVN_UI:-1}"
    export PAPERCUT_STORE_GAME="1"
    export PAPERCUT_GAME_DIR="$share/extracted"
    export PAPERCUT_GAME_LIB="$libexec/${gameLibName}"
    export PAPERCUT_FONT_DIR="\''${PAPERCUT_FONT_DIR:-${dejavu_fonts}/share/fonts/truetype}"
    export PAPERCUT_AOC_BASE_ID="$aoc_base_id"
    # Readonly dump + recompiled library stay in the store; XDG holds only writable state.
    exec "$libexec/papercut" "\$@"
    EOF
    chmod +x "$out/bin/${pname}"

    ${lib.optionalString buildIsDarwin ''
      wrapProgram "$out/bin/${pname}" \
        --set VK_ICD_FILENAMES "${moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json" \
        --set VK_DRIVER_FILES "${moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json" \
        --prefix DYLD_LIBRARY_PATH : ${runtimeLibPath}
    ''}
    ${lib.optionalString (!buildIsDarwin) ''
      wrapProgram "$out/bin/${pname}" \
        --prefix LD_LIBRARY_PATH : ${runtimeLibPath}
    ''}

    install -Dm644 build/papercut.png \
      "$out/share/icons/hicolor/256x256/apps/${pname}.png"
    cat > "$out/share/applications/${pname}.desktop" <<EOF
    [Desktop Entry]
    Type=Application
    Name=Paper Cut Recomp
    Comment=Native PC static recompilation of Snipperclips
    Exec=${pname}
    Icon=${pname}
    Categories=Game;
    Terminal=false
    EOF

    install -Dm644 LICENSE "$out/share/licenses/${pname}/LICENSE"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    test -x "$out/bin/${pname}"
    test -f "$out/share/${pname}/extracted/exefs/main"
    test -f "$out/share/${pname}/extracted/romfs/Data/globalgamemanagers"
    test -f "$out/libexec/${pname}/${gameLibName}"
    test -f "$out/libexec/${pname}/pcgame.abi"

    ${lib.optionalString buildIsDarwin ''
      otool -L "$out/libexec/${pname}/papercut" | grep -q 'libSDL3'
      otool -L "$out/libexec/${pname}/papercut" | grep -q 'libshaderc_shared'
    ''}
    ${lib.optionalString (!buildIsDarwin) ''
      if ldd "$out/libexec/${pname}/papercut" | grep -q 'not found'; then
        echo "unresolved shared library in papercut" >&2
        ldd "$out/libexec/${pname}/papercut" | grep 'not found' >&2
        exit 1
      fi
    ''}

    smoke=$(mktemp -d)
    PAPERCUT_DATA_ROOT="$smoke" "$out/bin/${pname}" --probe | grep -q "papercut --probe: layout-only mode"

    # No display/GPU in the Nix sandbox: the real NVN/Vulkan path initializes the store
    # game (pcgame.so, 7 NSOs, RomFS, AOC) and then aborts cleanly at SDL_Init.
    set +e
    PAPERCUT_DATA_ROOT="$smoke" PAPERCUT_NO_AUDIO=1 \
      timeout 10 "$out/bin/${pname}" --play >/dev/null 2>&1
    set -e
    test -f "$smoke/papercut.log"
    grep -F 'relocated main' "$smoke/papercut.log"
    grep -F 'relocated sdk' "$smoke/papercut.log"
    if [ -d "$out/share/${pname}/extracted/aoc/1" ]; then
      grep -F 'mounted AOC index 1' "$smoke/papercut.log"
    fi
    ${lib.optionalString buildIsDarwin ''
      # In the Nix sandbox AppKit has no window server and aborts inside SDL_VideoInit
      # (Cocoa_RegisterApp) before SDL_Init can return an error.
      grep -Eq 'FATAL: SDL_Init|Cocoa_RegisterApp|SDL_VideoInit' "$smoke/papercut.log"
    ''}
    ${lib.optionalString (!buildIsDarwin) ''
      grep -F 'FATAL: SDL_Init' "$smoke/papercut.log"
    ''}
    if grep -E 'cannot load|cannot open|Build Required|Select Extracted Folder' "$smoke/papercut.log"; then
      echo "install check: store game failed to load bundled assets" >&2
      cat "$smoke/papercut.log" >&2
      exit 1
    fi
    if [ -e "$smoke/extracted" ] || [ -e "$smoke/pcgame.so" ]; then
      echo "install check: readonly game files were written under XDG" >&2
      exit 1
    fi

    runHook postInstallCheck
  '';

  passthru = {
    inherit gameData gameLib;
    updateScript = nix-update-script {
      extraArgs = [
        "--version-regex"
        "^v([0-9.]+)$"
      ];
    };
  };

  meta = {
    description = "Static recompilation of Snipperclips (Nintendo Switch) for Linux and macOS, with the user's own dump prepared at build time";
    homepage = "https://github.com/rydof/PaperCutRecomp";
    license = lib.licenses.mit;
    mainProgram = pname;
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
}
