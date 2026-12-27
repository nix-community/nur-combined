{
  lib,
  stdenv,
  fetchFromGitHub,
  makeWrapper,
  patchelf,
  cmake,
  ninja,
  pkg-config,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  robin-map,
  zydis,
  glslang,
  sdl3,
  ffmpeg_6,
  fmt,
  boost,
  xxhash,
  libx11,
  protobuf,
  nlohmann_json,
  openssl,
  zlib,
  libpng,
  miniupnpc,
  coreutils,
  gawk,
  bash,
  # abseil-cpp: the shared libraries protobuf's own library needs at load time.
  nixpkgs_pkgs,
  # Unpacks the user's own game dumps (PS4 PKG files) during the build.
  liborbispkg-pkgtool,
  # The user's own game dumps: the base game and the 1.28 update as PS4 PKG files.
  # The game's own files are never copied into the source tree or shared.
  driveclub,
}:

let
  version = "0.5.1";

  src = fetchFromGitHub {
    owner = "OverkillLabs3";
    repo = "driveclub-recomp";
    tag = "v${version}";
    hash = "sha256-ViN8wggGJA2uts2rKErqvY3/EyVhTfo4rQSFeLJRjXY=";
  };

  # The unpacker memory-maps each PKG read-write, so it gets a copy of the store file. These
  # dumps are fake PKGs, which open with an all-zero passcode.
  passcode = "00000000000000000000000000000000";

  # PkgTool reads each compressed PFS sector with a single DeflateStream.Read, which on .NET 6+
  # may return only part of the sector: the rest stays zero and the game files come out corrupt
  # (game.ndx loses its record table and the game faults right after looking up global.rpk).
  pkgtool = liborbispkg-pkgtool.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./liborbispkg-pfsc-full-sector-read.patch ];
  });

  # Libraries the runtime and the GPU library load at run time.
  runtimeLibs = [
    vulkan-loader
    sdl3
    ffmpeg_6
    fmt
    boost
    xxhash
    libx11
    protobuf
    nixpkgs_pkgs.abseil-cpp
    nlohmann_json
    openssl
    zlib
    libpng
    miniupnpc
    zydis
  ];
in
stdenv.mkDerivation {
  pname = "driveclub-recomp";
  inherit src version;

  patches = [
    ./nix-store-prep-launcher.patch
    ./nix-store-prep-apprun.patch
    ./vulkan-extent2d-ambiguous.patch
  ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    patchelf
    makeWrapper
    glslang
    pkgtool
  ];

  buildInputs = [
    vulkan-headers
    vulkan-memory-allocator
    robin-map
  ]
  ++ runtimeLibs;

  hardeningDisable = [ "all" ];

  # Recomp games: portable x86-64-v3 (stdenv CC wrapper injects this into build-linux.sh).
  NIX_CFLAGS_COMPILE = lib.optionalString stdenv.hostPlatform.isx86_64 "-march=x86-64-v3";

  # build-linux.sh runs its own CMake projects.
  dontUseCmakeConfigure = true;

  # The loader is linked -no-pie on purpose: the game packs host pointers into 40 bits, so the
  # executable and its heap stay in the low address range.
  buildPhase = ''
    runHook preBuild

    export BB_VULKAN_HEADERS="${vulkan-headers}/include"
    export BB_LTO=ON
    bash build-linux.sh

    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck

    ./out/driveclub-cpu-selftest

    # The upstream Linux CI gate: the CJK font fallback without any game files.
    cc -O2 -pthread -I. -Isrc tools/font_cjk_fallback_test.c -lm -o out/font_cjk_fallback_test
    ./out/font_cjk_fallback_test

    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    app=$out/usr
    share=$app/share/driveclub-recomp
    game=$share/game
    data=$share/data
    mkdir -p "$out/bin" "$out/libexec/driveclub-recomp" "$app/bin" \
      "$app/lib/driveclub-recomp/gpu" "$share/patches" "$share/fonts" "$game"

    install -m755 out/driveclub-probe out/driveclub-prepare out/driveclub-launcher \
      out/driveclub-cpu-selftest "$app/bin"
    install -m755 out/gpu/libdcgpu.so "$app/lib/driveclub-recomp/gpu/libdcgpu.so"

    install -m644 launcher/assets/fonts/001futura-webfont.ttf "$share/fonts/"
    install -m644 packaging/release/trophies.tsv "$share/"
    install -m644 packaging/release/THIRD_PARTY_NOTICES.txt "$share/"
    install -m644 patches/DriveClub.xml "$share/patches/"
    printf '%s\n' "${version}" > "$share/version.txt"

    # Unpack the base game and the 1.28 update into one merged folder. The updater opens each
    # PKG read-write, so work on a copy in the build directory (same file system as the store).
    work=$(mktemp -d /build/pkg.XXXXXX)
    for pkg in ${driveclub}/*.pkg; do
      echo "Unpacking $(basename "$pkg") ..."
      cp --reflink=auto -- "$pkg" "$work/pkg.pkg"
      chmod u+w "$work/pkg.pkg"
      pkgtool pkg_extract --passcode ${passcode} "$work/pkg.pkg" "$game"
      # pkg_extract leaves out sce_sys/param.sfo, which is a PKG entry and not a file of the
      # image; the launcher reads it to check the game version. A PSF starts with \0PSF.
      entry=0
      while [ "$entry" -lt 32 ]; do
        if pkgtool pkg_extractentry --passcode ${passcode} "$work/pkg.pkg" "$entry" \
          "$work/entry.bin" >/dev/null 2>&1 &&
          [ "$(od -An -tx1 -N4 "$work/entry.bin" | tr -d ' \n')" = 00505346 ]; then
          mkdir -p "$game/uroot/sce_sys"
          cp "$work/entry.bin" "$game/uroot/sce_sys/param.sfo"
          break
        fi
        entry=$((entry + 1))
      done
      rm -f "$work/pkg.pkg" "$work/entry.bin"
    done
    rmdir "$work"

    # First-start preparation, done here so the game starts without it.
    "$app/bin/driveclub-prepare" --update "$game/uroot" --base "$game/uroot" \
      --work "$data" --patches "$share/patches/DriveClub.xml"

    # AppRun is the install-root entry (AppDir layout). With DRIVECLUB_PREP_DIR set it
    # launches the store prep; without it (custom dumps) it can still prepare.
    install -m755 packaging/appimage/AppRun "$out/libexec/driveclub-recomp/AppRun"
    substituteInPlace "$out/libexec/driveclub-recomp/AppRun" \
      --replace-fail 'DriveClub.AppImage' 'driveclub-recomp'

    # Readonly dump + Nix-built prep stay in the store. XDG only holds writable state.
    cat > "$out/bin/driveclub-recomp" <<EOF
    #!${bash}/bin/bash
    set -eu
    share=$share
    data=\''${DRIVECLUB_DATA_DIR:-\''${XDG_DATA_HOME:-\$HOME/.local/share}/driveclub-recomp}
    mkdir -p "\$data"
    game=\''${DRIVECLUB_GAME_DUMP:-$game/uroot}
    find_dump_dir() {
      name=\$1
      if [ -f "\$game/\$name" ]; then
        printf '%s\n' "\$game"
        return 0
      fi
      for dir in "\$game"/*/; do
        if [ -f "\$dir/\$name" ]; then
          printf '%s\n' "\''${dir%/}"
          return 0
        fi
      done
      return 1
    }
    if [ -z "\''${DRIVECLUB_UPDATE_DIR:-}" ]; then
      DRIVECLUB_UPDATE_DIR=\$(find_dump_dir eboot.bin || true)
      export DRIVECLUB_UPDATE_DIR
    fi
    if [ -z "\''${DRIVECLUB_BASE_DIR:-}" ]; then
      DRIVECLUB_BASE_DIR=\$(find_dump_dir game000.dat || true)
      export DRIVECLUB_BASE_DIR
    fi
    # Bundled dump: use the Nix-built prep in the store (never copy it into XDG).
    if [ -z "\''${DRIVECLUB_PREP_DIR:-}" ] &&
      [ "\''${DRIVECLUB_UPDATE_DIR:-}" = "$game/uroot" ] &&
      [ "\''${DRIVECLUB_BASE_DIR:-}" = "$game/uroot" ]; then
      export DRIVECLUB_PREP_DIR=$share/data/prep
    fi
    export DRIVECLUB_DATA_DIR="\$data"
    APPDIR=$out
    export APPDIR
    exec $out/libexec/driveclub-recomp/AppRun "\$@"
    EOF
    chmod +x "$out/bin/driveclub-recomp"

    wrapProgram "$out/bin/driveclub-recomp" \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils
          gawk
          bash
        ]
      }

    # build-linux.sh puts its build directory in the rpaths; replace them with the store paths.
    libs="${lib.makeLibraryPath (map lib.getLib runtimeLibs)}:${stdenv.cc.cc.lib}/lib"
    rpath="$out/usr/lib/driveclub-recomp/gpu:$libs"
    patchelf --set-rpath "$rpath" "$out/usr/bin/driveclub-probe"
    patchelf --set-rpath "$rpath" "$out/usr/lib/driveclub-recomp/gpu/libdcgpu.so"
    patchelf --set-rpath "$libs" \
      "$out/usr/bin/driveclub-launcher" "$out/usr/bin/driveclub-prepare" \
      "$out/usr/bin/driveclub-cpu-selftest"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    # The game data is unpacked and prepared by this build.
    test -f "$out/usr/share/driveclub-recomp/game/uroot/eboot.bin"
    test -f "$out/usr/share/driveclub-recomp/game/uroot/sce_sys/param.sfo"
    test -f "$out/usr/share/driveclub-recomp/data/prep/boot-linked.bin"
    # The archive index must be whole: the record table follows the name table and starts with
    # the 0x12345678 marker (same walk as tools/unlock_linux.cpp). A partly inflated PKG sector
    # leaves zeros there.
    ndx="$out/usr/share/driveclub-recomp/game/uroot/game.ndx"
    u8() { od -An -tu1 -j "$1" -N1 "$ndx" | tr -d ' '; }
    u32() { od -An -tu4 -j "$1" -N4 "$ndx" | tr -d ' '; }
    p=$((0x3C))
    p=$((p + 1 + 2 * $(u8 $p)))
    p=$((p + 4 + $(u32 $p)))
    if [ "$(u32 $p)" != $((0x12345678)) ]; then
      echo "install check: game.ndx is corrupt (no record marker at $p)" >&2
      exit 1
    fi

    DRIVECLUB_DATA_DIR=$(mktemp -d) "$out/bin/driveclub-recomp" --version | grep -qx '${version}'
    DRIVECLUB_DATA_DIR=$(mktemp -d) "$out/bin/driveclub-recomp" --selftest
    # The game was prepared by the build: starting it must use the store prep, not re-prepare.
    smoke=$(mktemp -d)
    if DRIVECLUB_DATA_DIR="$smoke" "$out/bin/driveclub-recomp" --play 2>&1 |
      grep -q 'Preparing the game files'; then
      echo "install check: the prepared game files were not reused" >&2
      exit 1
    fi
    # Readonly prep must stay in the store — never land under XDG/HOME.
    if [ -e "$smoke/prep" ]; then
      echo "install check: prep was written under DRIVECLUB_DATA_DIR" >&2
      exit 1
    fi
    for binary in "$out"/usr/bin/driveclub-probe "$out"/usr/bin/driveclub-prepare \
      "$out"/usr/bin/driveclub-launcher "$out"/usr/lib/driveclub-recomp/gpu/libdcgpu.so; do
      if ldd "$binary" | grep -q 'not found'; then
        echo "unresolved shared library in $binary" >&2
        ldd "$binary" | grep 'not found' >&2
        exit 1
      fi
    done
    runHook postInstallCheck
  '';

  meta = {
    description = "Static recompilation of DriveClub (PS4, 1.28) for Linux, with the user's own game dumps unpacked and prepared";
    homepage = "https://github.com/OverkillLabs3/driveclub-recomp";
    license = lib.licenses.gpl2Only;
    mainProgram = "driveclub-recomp";
    platforms = [ "x86_64-linux" ];
  };
}
