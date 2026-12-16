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
  ffmpeg-headless,
  gcc,
  libopus,
  miniz,
  sdl3,
  shaderc,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  zlib,
  nix-update-script,
  fastrmx,
  gameDump ? fastrmx,
  baseGame ? "${gameDump}/FAST RMX [01009510001CA000][v0] (0.82 GB).nsz",
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
}:

let
  pname = "fastrmx-recomp";
  version = "0.2.14";
  stdenv = llvmPackages.stdenv;

  generatorPython = python3.withPackages (ps: [
    ps.capstone
    ps.lz4
    ps.unicorn
  ]);

  nsz = python3Packages.nsz.override { withGUI = false; };

  runtimeLibraries = [
    ffmpeg-headless
    gcc.cc.lib
    libopus
    miniz
    sdl3
    shaderc
    vulkan-loader
    zlib
  ];

  runtimeLibPath = lib.makeLibraryPath (map lib.getLib runtimeLibraries);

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

      keys_dir=${keys}
      if [ -f "$keys_dir/prod.keys" ]; then
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir/prod.keys" > "$TMPDIR/prod.keys"
        if [ -f "$keys_dir/title.keys" ]; then
          cp "$keys_dir/title.keys" "$TMPDIR/title.keys"
        else
          touch "$TMPDIR/title.keys"
        fi
      else
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir" > "$TMPDIR/prod.keys"
        touch "$TMPDIR/title.keys"
      fi
      test -s "$TMPDIR/prod.keys"

      ${generatorPython}/bin/python ${./extract-dump.py} \
        --base "${baseGame}" \
        --keys "$TMPDIR/prod.keys" \
        --title-keys "$TMPDIR/title.keys" \
        --out "$PWD/extracted"

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a --reflink=auto extracted/exefs "$out/exefs"
      cp -a --reflink=auto extracted/romfs "$out/romfs"
      runHook postInstall
    '';
  };
in
stdenv.mkDerivation (finalAttrs: {
  inherit pname version;

  src = fetchFromGitHub {
    owner = "hcc35980-ai";
    repo = "FASTRMX-Recomp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-cyr/6M7OJH1UJRaj8N39r8ruSULnPHZcYqt+ZZ7qeLw=";
  };

  patches = [
    ./linux-nix.patch
    ./linux-menu-font.patch
    ./linux-imagebase.patch
    ./nix-store-game.patch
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
    vulkan-memory-allocator
  ];

  # System miniz (no tools/fetch_miniz.sh network); x86-64-v3 via Makefile GENARCH.
  enableParallelBuilding = true;
  dontConfigure = true;
  makeFlags = [
    "B=build"
    "MINIZ_LIBS=-lminiz"
    "LINUX_LDFLAGS=-Wl,-rpath,${runtimeLibPath}"
  ];

  postPatch = ''
    # Point make gen at the store-extracted game files without copying RomFS into the build tree.
    mkdir -p extracted
    ln -s ${gameData}/exefs extracted/exefs
    ln -s ${gameData}/romfs extracted/romfs

    # Makefile does `cd tools && ../$(PY)`; keep PY relative (tools/venv/bin/python).
    mkdir -p tools/venv/bin
    ln -s ${generatorPython}/bin/python tools/venv/bin/python
  '';

  buildPhase = ''
    runHook preBuild

    # Runtime first (no generated code yet), then lift + link lasgame.so.
    make -j"$NIX_BUILD_CORES" $makeFlags build/lasrecomp
    make $makeFlags gen
    make -j"$NIX_BUILD_CORES" $makeFlags build/lasrecomp build/lasgame.so

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    app="$out/libexec/${pname}"
    runtime="$app/usr/bin"
    share="$out/share/${pname}"
    mkdir -p "$runtime" "$share" "$out/bin" "$out/share/applications" "$out/share/icons/hicolor/1024x1024/apps"

    install -Dm755 build/lasrecomp "$runtime/lasrecomp"
    install -Dm755 build/lasgame.so "$runtime/lasgame.so"
    install -Dm644 build/lasgame.so.id "$runtime/lasgame.so.id"

    # Game folder the runtime loads: exefs/romfs from the dump, lasgame beside them.
    mkdir -p "$share/extracted"
    ln -s ${gameData}/exefs "$share/extracted/exefs"
    ln -s ${gameData}/romfs "$share/extracted/romfs"
    ln -s "$runtime/lasgame.so" "$share/extracted/lasgame.so"
    ln -s "$runtime/lasgame.so.id" "$share/extracted/lasgame.so.id"

    # Resources looked up next to the executable (runtime/paths.c rt_resource).
    printf '%s\n' "v${finalAttrs.version}" > "$runtime/version.txt"
    install -Dm644 docs/fast/icon_1024.png "$runtime/icon.png"
    install -t "$runtime" -m644 \
      third_party/fonts/Baloo2/Baloo2-SemiBold.ttf \
      third_party/fonts/BIZUDPGothic/BIZUDPGothic-Regular.ttf \
      third_party/fonts/DejaVu/DejaVuSans.ttf \
      third_party/fonts/DejaVu/DejaVuSans-Bold.ttf

    cat > "$out/bin/${pname}" <<EOF
    #!/bin/sh
    set -eu
    data="\''${LARECOMP_DATA_ROOT:-\''${XDG_DATA_HOME:-\$HOME/.local/share}/${pname}}"
    mkdir -p "\$data/save" "\$data/cache"
    export LARECOMP_DATA_ROOT="\$data"
    export LARECOMP_STORE_GAME="\''${LARECOMP_STORE_GAME:-1}"
    export LARECOMP_GAME_DIR="\''${LARECOMP_GAME_DIR:-$share/extracted}"
    # Readonly dump + recompiled code stay in the store; XDG only holds writable state.
    exec "$runtime/lasrecomp" "\$LARECOMP_GAME_DIR" "\$@"
    EOF
    chmod +x "$out/bin/${pname}"

    wrapProgram "$out/bin/${pname}" \
      --prefix LD_LIBRARY_PATH : ${runtimeLibPath}

    install -Dm644 docs/fast/icon_1024.png \
      "$out/share/icons/hicolor/1024x1024/apps/FAST-RMX.png"
    cat > "$out/share/applications/${pname}.desktop" <<EOF
    [Desktop Entry]
    Type=Application
    Name=FAST RMX Recomp
    Comment=Native PC recompilation of FAST RMX
    Exec=${pname}
    Icon=FAST-RMX
    Categories=Game;
    Terminal=false
    EOF

    licenses="$out/share/licenses/${pname}"
    install -Dm644 LICENSE "$licenses/LICENSE"
    install -m644 third_party/fonts/Baloo2/OFL.txt "$licenses/Baloo2.txt"
    install -m644 third_party/fonts/BIZUDPGothic/OFL.txt "$licenses/BIZUDPGothic.txt"
    install -m644 third_party/fonts/DejaVu/LICENSE "$licenses/DejaVu.txt"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    test -x "$out/bin/${pname}"
    test -f "$out/share/${pname}/extracted/exefs/main"
    test -f "$out/share/${pname}/extracted/lasgame.so"
    test -f "$out/libexec/${pname}/usr/bin/version.txt"
    grep -qx 'v${finalAttrs.version}' "$out/libexec/${pname}/usr/bin/version.txt"

    if ldd "$out/libexec/${pname}/usr/bin/lasrecomp" | grep -q 'not found'; then
      echo "unresolved shared library in lasrecomp" >&2
      ldd "$out/libexec/${pname}/usr/bin/lasrecomp" | grep 'not found' >&2
      exit 1
    fi

    # No display in the sandbox: the title screen aborts at SDL_Init. Still check that the
    # store game is selected and that nothing is copied into the writable data root.
    smoke=$(mktemp -d)
    set +e
    LARECOMP_DATA_ROOT="$smoke" LARECOMP_HIDDEN=1 LARECOMP_NO_AUDIO=1 \
      timeout 5 "$out/bin/${pname}" >/dev/null 2>&1
    set -e
    test -f "$smoke/lasrecomp.log"
    grep -F 'FATAL: SDL_Init' "$smoke/lasrecomp.log"
    if grep -E 'Game files needed|SELECT GAME FILE|FIRST-TIME SETUP|hactool|No game selected' "$smoke/lasrecomp.log"; then
      echo "install check: store game still asked for a dump" >&2
      cat "$smoke/lasrecomp.log" >&2
      exit 1
    fi
    if [ -e "$smoke/extracted" ]; then
      echo "install check: extracted game was written under XDG" >&2
      exit 1
    fi
    grep -F "$out/share/${pname}/extracted" "$smoke/fast_game_path.txt"

    runHook postInstallCheck
  '';

  passthru = {
    inherit gameData;
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Static recompilation of FAST RMX (Switch 1.0.0) for Linux, with the user's own dump prepared at build time";
    homepage = "https://github.com/hcc35980-ai/FASTRMX-Recomp";
    license = lib.licenses.mit;
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
  };
})
