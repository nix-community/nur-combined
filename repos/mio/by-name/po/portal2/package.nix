{
  lib,
  fetchgit,
  pkgsi686Linux,
  python3,
  perl,
  pkg-config,
  file,
  git,
  git-lfs,
  nix-prefetch-git,
  writeShellApplication,
}:

let
  p = pkgsi686Linux;
  reconstruction = fetchgit {
    url = "https://github.com/coldsofthardware/portal2-reconstruction.git";
    rev = "bdd015e96addae88181c9ed957aed3969448e680";
    hash = "sha256-WryxbDudl9m8ZZvmFLNGdTzw3rLoM7xnNF6kOtUGnrw=";
  };
in
p.stdenv.mkDerivation {
  pname = "portal2";
  version = "0-unstable-2026-11-30";

  src = fetchgit {
    url = "https://github.com/3kh0/portal-2.git";
    rev = "cbd804efac775f8b8a2d64b8b4d8960a3a8712bb";
    fetchLFS = true;
    hash = "sha256-QyEY2BYZ/Z/x4vrsncQFvyO4COsHj3YHQlauVdxKTiM=";
  };

  nativeBuildInputs = [
    python3
    perl
    pkg-config
    file
  ];

  buildInputs = with p; [
    alsa-lib
    fontconfig
    freetype
    libGL
    libGLU
    libpng
    libpulseaudio
    libuuid
    libx11
    sdl2-compat
    zlib
  ];

  strictDeps = true;
  hardeningDisable = [ "format" ];
  enableParallelBuilding = true;
  dontConfigure = true;

  postPatch = ''
    cp -r "${reconstruction}/tools" reconstruction-tools
    chmod -R u+w reconstruction-tools
    substituteInPlace reconstruction-tools/apply_overlay.sh \
      --replace-fail 'OVERLAY="$REPO_ROOT/overlay"' 'OVERLAY="${reconstruction}/overlay"'
    patchShebangs reconstruction-tools
    reconstruction-tools/apply_overlay.sh "$PWD"
    chmod -R u+w .
    python3 reconstruction-tools/apply_leak_tree_fixes.py "$PWD"
    patchShebangs build_linux_support_libs.sh devtools thirdparty/protobuf-2.3.0
    substituteInPlace devtools/makefile_base_posix.mak \
      --replace-fail 'CCACHE := $(SRCROOT)/devtools/bin/linux/ccache' 'CCACHE :='
    find . -name '*.mak' -type f -exec sed -i \
      -e 's@/usr/include/SDL2@${lib.getDev p.sdl2-compat}/include/SDL2@g' \
      -e 's@/usr/include/freetype2@${lib.getDev p.freetype}/include/freetype2@g' {} +
    sed -i 's@/tmp/portal2-@$TMPDIR/portal2-@g' reconstruction-tools/build_linux.sh
    # Require the source-built libraries and use SDL from buildInputs.
    rm -f lib/public/linux32/{libprotobuf.a,libsteam_api.so,libSDL2.so,libSDL2-2.0.so.0} \
      lib/public/libsteam_api_linux.so
    substituteInPlace reconstruction-tools/build_linux.sh \
      --replace-fail 'if [ -f thirdparty/protobuf-2.3.0/build-linux32/src/.libs/libprotobuf.a ]; then
        cp thirdparty/protobuf-2.3.0/build-linux32/src/.libs/libprotobuf.a lib/public/linux32/libprotobuf.a
      fi' \
        'if [ "$rc" -ne 0 ]; then
          tail -50 "$TMPDIR/portal2-linux-build-logs/protobuf.log" >&2
          exit "$rc"
        fi
        cp thirdparty/protobuf-2.3.0/build-linux32/src/.libs/libprotobuf.a lib/public/linux32/libprotobuf.a || exit 1' \
      --replace-fail 'echo "libsteam_api replacement failed; see $TMPDIR/portal2-linux-build-logs/libsteam_api.log"' \
        'tail -50 "$TMPDIR/portal2-linux-build-logs/libsteam_api.log" >&2; exit 1'
    substituteInPlace reconstruction-tools/build_linux.sh \
      --replace-fail "rr_flags='-m32" "rr_flags='-std=gnu++11 -m32"
    # MaterialSystem links the just-built shader library.
    substituteInPlace reconstruction-tools/build_linux.sh \
      --replace-fail 'build_one materialsystem materialsystem_linux.mak materialsystem/obj_materialsystem_linux/release/materialsystem_linux.so materialsystem
    build_one materialsystem/shaderlib shaderlib_linux.mak lib/public/shaderlib_linux.a shaderlib' 'build_one materialsystem/shaderlib shaderlib_linux.mak lib/public/shaderlib_linux.a shaderlib
    build_one materialsystem materialsystem_linux.mak materialsystem/obj_materialsystem_linux/release/materialsystem_linux.so materialsystem'
    substituteInPlace build_linux_support_libs.sh \
      --replace-fail '-j1' '-j"$NIX_BUILD_CORES"'
    # The overlay's tier0 makefile omits the POSIX console-color definitions.
    sed -i '/^    logging[.]cpp /p; s/^    logging[.]cpp /    win32consoleio.cpp /' \
      tier0/tier0_linux32.mak
    printf '%s\n\t%s\n\t%s\n' \
      '$(OBJ_DIR)/win32consoleio.o : $(PWD)/win32consoleio.cpp $(PWD)/tier0_linux32.mak $(SRCROOT)/devtools/makefile_base_posix.mak' \
      '$(PRE_COMPILE_FILE)' '$(COMPILE_FILE) $(POST_COMPILE_FILE)' >> tier0/tier0_linux32.mak
    for module in tier0 vstdlib; do
      substituteInPlace "$module/$module"_linux32.mak \
        --replace-fail 'GCC_ExtraLinkerFlags=' "GCC_ExtraLinkerFlags=-Wl,-soname,lib$module.so"
    done
    # The physics module uses g_pCVar from the engine interfaces library.
    substituteInPlace build_vphysics_dll_only.py \
      --replace-fail "ROOT/'lib/public/linux32/tier2.a'," \
        "ROOT/'lib/public/linux32/tier2.a',ROOT/'lib/public/linux32/interfaces.a'," \
      --replace-fail "'-shared','-o'" "'-shared','-Wl,--no-undefined','-o'"
    # The VPC makefile sets its archive operation only for make's default AR.
    unset AR
    export CC=gcc CXX=g++
    export NIX_CFLAGS_COMPILE="$NIX_CFLAGS_COMPILE -fpermissive"
  '';

  buildPhase = ''
    runHook preBuild
    reconstruction-tools/build_linux.sh "$PWD" "$NIX_BUILD_CORES"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    export SOURCE_ROOT="$PWD"
    export RUNTIME_ROOT="$out/share/portal2"
    copy_built() {
      install -Dm755 "$SOURCE_ROOT/$1" "$RUNTIME_ROOT/$2"
    }
    # Read the source-built module paths from the upstream runtime manifest.
    awk '/^copy_built / { print }' reconstruction-tools/setup_runtime.sh > install-modules.sh
    source install-modules.sh
    copy_built lib/public/linux32/libsteam_api.so bin/libsteam_api.so
    for tool in vbsp_linux vvis_linux vrad_linux; do
      install -Dm755 "../game/bin/$tool" "$RUNTIME_ROOT/bin/$tool"
      mkdir -p "$RUNTIME_ROOT/bin/linux32"
      ln -s "../$tool" "$RUNTIME_ROOT/bin/linux32/$tool"
    done
    gcc -m32 -O2 -fPIC -pie -DPOSIX -D_POSIX -DLINUX -D_LINUX \
      launcher_main/main.cpp -o "$RUNTIME_ROOT/portal2_linux" -ldl
    for module in "$RUNTIME_ROOT"/bin/*_linux.so; do
      name=$(basename "$module" _linux.so)
      ln -s "$name"_linux.so "$RUNTIME_ROOT/bin/$name.so"
    done
    for module in client server; do
      ln -s "$module.so" "$RUNTIME_ROOT/portal2/bin/''${module}_linux.so"
    done
    ln -s vphysics.so "$RUNTIME_ROOT/bin/vphysics_linux.so"
    reconstruction-tools/sync_linux_runtime.sh "$RUNTIME_ROOT"
    runHook postInstall
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-portal2";
    runtimeInputs = [
      git
      git-lfs
      nix-prefetch-git
      python3
    ];
    text = ''exec python3 ${./update.py} "$@"'';
  };

  meta = {
    description = "Source-built components for the Portal 2 Linux reconstruction";
    homepage = "https://github.com/coldsofthardware/portal2-reconstruction";
    license = lib.licenses.unfree;
    platforms = [
      "i686-linux"
      "x86_64-linux"
    ];
  };
}
