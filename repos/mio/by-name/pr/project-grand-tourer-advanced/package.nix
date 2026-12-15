{
  lib,
  clangStdenv,
  stdenvNoCC,
  fetchgit,
  fetchurl,
  cmake,
  ninja,
  pkg-config,
  python3,
  SDL2,
  glslang,
  spirv-cross,
  vulkan-headers,
  vulkan-loader,
  makeWrapper,
  writeShellApplication,
  cacert,
  git,
  nix,
  nix-prefetch-git,
  rpcs3,
  p7zip,
  gt6bces01893,
  gameFiles ? gt6bces01893,
  generatedGameData ? null,
}:

let
  version = "0.1.0-unstable-2026-12-14";
  src = fetchgit {
    url = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced.git";
    tag = "v20261215-0146";
    fetchSubmodules = true;
    hash = "sha256-rSB/RRHpYjIpZtx7Bi2efKwlH3VEGuewtRleAV2PqHw=";
  };

  # Python with ps3recomp tool dependencies for the lift pipeline.
  python = python3.withPackages (ps: [
    ps.pycryptodome
    ps.capstone
    ps.construct
    ps.tabulate
    ps.tqdm
  ]);

  # RPCS3 game patches for BCES01893 01.22, used by tools/rpcs3_patches.py to
  # generate the port's run-time switches and insn-patches.
  rpcs3PatchYml = fetchurl {
    name = "rpcs3-gt6-patch.yml";
    url = "https://raw.githubusercontent.com/illusionyy/rpcs3-game-patch/main/patch.yml";
    hash = "sha256-IBiK8TLxVO1PqMA9AhuP3r5MOr/wEglWozrHr/+UaKs=";
  };

  # Official 1.22 PKG: PDIPFS patch tree for /dev_hdd0/game/BCES01893/USRDIR.
  updatePkg = fetchurl {
    name = "gt6-01.22-update.pkg";
    url = "https://archive.org/download/Gran_Turismo_6_Update_Files/EP9001-BCES01893_00-0000000000000000-A0122-V0100-PE.pkg";
    hash = "sha256-7s4af1OMJzgq5nLho/PM6W5CNeOpWHf0f78b1pBXFxQ=";
  };

  pkgExtract = fetchurl {
    name = "pkg_extract.py";
    url = "https://raw.githubusercontent.com/sp00nznet/ps3recomp/master/tools/pkg_extract.py";
    hash = "sha256-7PTBq8bgzn2Izv9XkqNMzNmyPKN2NNUElofYBc65EEo=";
  };

  # Expensive lift + compile. Kept as its own derivation so the thin runtime
  # wrapper below can change without re-lifting.
  unwrapped = clangStdenv.mkDerivation {
    # Keep this pname identical to the previous top-level package so the
    # already-built lift stays a cache hit when only the launcher changes.
    pname = "project-grand-tourer-advanced";
    inherit version src;

    # Upstream's source tree is the Windows/D3D12 port. linux-port.patch wires the
    # host runner and the build to ps3recomp's Vulkan RSX backend instead; see the
    # patch header for the list of changes.
    patches = [ ./linux-port.patch ];

    postPatch = ''
      # patches/*.patch in the release were generated on a Windows checkout
      # (CRLF). Normalise each patch and the files it touches to LF first, or
      # GNU patch rejects the hunks on a POSIX tree.
      applyGt6Patch() {
        sed 's/\r$//' "$1" > "$TMPDIR/gt6.patch"
        sed -n 's|^+++ b/||p' "$TMPDIR/gt6.patch" | sort -u | while read -r f; do
          if [ -f "ps3recomp/$f" ]; then
            sed -i 's/\r$//' "ps3recomp/$f"
          fi
        done
        patch -d ps3recomp -p1 --forward --silent < "$TMPDIR/gt6.patch"
      }
      for patchFile in patches/*.patch; do
        applyGt6Patch "$patchFile"
      done
      patch -d ps3recomp -p1 --forward --silent \
        < ${./ps3recomp-linux-live-draw-stubs.patch}

      # The runner builds its folder paths with the Windows separator; a POSIX
      # start then asks for a file named "game\EMAIN.ELF". Use the host separator
      # and look in the launch directory first (the store path is read-only).
      patch -p1 --forward --silent < ${./main-posix-paths.patch}

      # The movie-post path uses a Windows-only D3D11 converter; on Linux use a
      # no-op stub so the SPU fallback is always taken.
      cp ${./gt6_movie_gpu.h} gt6_movie_gpu.h
      patch -p0 --forward --silent < ${./gt6_movie_post-linux.patch}

      ${lib.optionalString (generatedGameData != null) ''
        # Use pre-lifted game data provided by the caller. prx_src is optional:
        # without it, empty libsre tables are linked (SPURS stays in the interpreter).
        cp -a ${generatedGameData}/recompiled/. recompiled/
        if [ -d ${generatedGameData}/prx_src ]; then
          cp -a ${generatedGameData}/prx_src/. prx_src/
        fi
      ''}

      # Sampler stubs are always required on Linux (ppu_loader nests them under
      # _WIN32). Empty libsre tables are only linked when the PRX lift is skipped.
      cp ${./gt6_linux_stubs.h} gt6_linux_stubs.h
      if [ ! -f prx_src/libsre/libsre_exports.c ]; then
        printf '\n#define GT6_LINUX_LIBSRE_STUBS\n#include "gt6_linux_stubs.h"\n' >> main.cpp
      else
        printf '\n#include "gt6_linux_stubs.h"\n' >> main.cpp
      fi

      ${lib.optionalString (generatedGameData == null) ''
        echo "=== GT6 full pipeline from game dump ==="

        # 1. Locate EMAIN.SELF in the game dump (directory or ISO).
        echo "--- Step 1: Locate EMAIN.SELF ---"
        mkdir -p "$TMPDIR/gamedata"
        if [ -d ${lib.escapeShellArg (toString gameFiles)} ]; then
          EMAIN_SELF="$(find ${lib.escapeShellArg (toString gameFiles)} -type f -name EMAIN.SELF -print -quit)"
          if [ -z "$EMAIN_SELF" ]; then
            echo "EMAIN.SELF not found in game dump" >&2
            exit 1
          fi
          cp "$EMAIN_SELF" "$TMPDIR/gamedata/EMAIN.SELF"
        else
          ISO_FILE=${lib.escapeShellArg (toString gameFiles)}
          ${lib.getExe p7zip} x "$ISO_FILE" \
            "PS3_GAME/USRDIR/EMAIN.SELF" -o"$TMPDIR/gamedata" || {
            echo "7z extraction failed" >&2
            exit 1
          }
          if [ ! -f "$TMPDIR/gamedata/PS3_GAME/USRDIR/EMAIN.SELF" ]; then
            echo "EMAIN.SELF not found after extraction" >&2
            exit 1
          fi
          mv "$TMPDIR/gamedata/PS3_GAME/USRDIR/EMAIN.SELF" "$TMPDIR/gamedata/EMAIN.SELF"
        fi

        # Verify the SELF has a valid SCE header (magic 0x53434500).
        MAGIC=$(dd if="$TMPDIR/gamedata/EMAIN.SELF" bs=1 count=4 2>/dev/null | od -An -tx1 | tr -d ' ')
        if [ "$MAGIC" != "53434500" ]; then
          echo "EMAIN.SELF has no valid SCE header (got: $MAGIC)." >&2
          echo "The game dump does not contain a usable GT6 SELF." >&2
          exit 1
        fi

        # 2. Decrypt EMAIN.SELF -> EMAIN.elf with RPCS3's CLI.
        # RPCS3 carries the SELF decryption keys; no firmware is needed for
        # APP-type SELFs (it prints "Missing Firmware" but succeeds).
        echo "--- Step 2: Decrypt EMAIN.SELF with RPCS3 ---"
        export HOME="$TMPDIR/rpcs3home"
        mkdir -p "$HOME"
        printf '9FF234B190B48AFE5AD0D89BBC864724\n' | env TMPDIR=/tmp ${lib.getExe rpcs3} --decrypt \
          "$TMPDIR/gamedata/EMAIN.SELF" || true
        if [ ! -f "$TMPDIR/gamedata/EMAIN.elf" ]; then
          echo "RPCS3 SELF decryption failed: EMAIN.elf not produced" >&2
          exit 1
        fi
        mkdir -p game
        cp "$TMPDIR/gamedata/EMAIN.elf" game/EMAIN.ELF
        echo "EMAIN.ELF ready: $(wc -c < game/EMAIN.ELF) bytes"

        # 3. Lift the game's PPU code.
        echo "--- Step 3: Lift game PPU code ---"
        mkdir -p out recompiled
        ${python}/bin/python3 ps3recomp/tools/ppu_loader.py game/EMAIN.ELF -o out/ || {
          echo "ppu_loader failed" >&2
          exit 1
        }

        # Turn RPCS3's GT6 1.22 patches into the port's run-time switches and
        # insn-patches (tools/rpcs3_patches.py). The scene-interval entries are
        # port-specific and not part of the RPCS3 patch file, so append them by
        # hand: they only need the lifter to emit the /* insn patch 0x... */
        # marker that post_lift.py keys on.
        ${python}/bin/python3 tools/rpcs3_patches.py ${lib.escapeShellArg (toString rpcs3PatchYml)} --emit || {
          echo "rpcs3_patches failed" >&2
          exit 1
        }
        ${python}/bin/python3 - <<'PY'
        import json
        p = 'out/EMAIN.insn_patches.json'
        d = json.load(open(p))
        entries = d.setdefault('patches', [])
        for addr, orig in (('0x001F9468', '0x38000001'), ('0x001F9470', '0x38000002')):
            entries.append({'addr': addr, 'orig': orig, 'new': orig,
                            'guard': 'g_gt6p_scene_interval',
                            'note': 'GT6 scene interval routing (post_lift)'});
        json.dump(d, open(p, 'w'), indent=1)
        PY
        # Declare the guard used by the appended scene-interval entries.
        ${python}/bin/python3 - <<'PY'
        import re
        p = 'gt6_patches.inc'
        s = open(p).read()
        for _g in ('g_gt6p_scene_interval', 'g_gt6p_exposure_scale_fix', 'g_gt6p_no_dof',
                   'g_gt6p_bloom_all_cameras', 'g_gt6p_no_motion_blur', 'g_gt6p_unlock_fps',
                   'g_gt6p_no_driver', 'g_gt6p_sharper_mlaa', 'g_gt6p_sharper_mlaa_strong'):
            if _g not in s:
                s = s.replace('extern "C" {\n', 'extern "C" {\nint %s = 0;\n' % _g, 1)
        open(p, 'w').write(s)
        PY

        ${python}/bin/python3 ps3recomp/tools/ppu_lifter.py game/EMAIN.ELF \
          --functions out/EMAIN.functions.json \
          --hle-stubs out/EMAIN.imports.json \
          --insn-patches out/EMAIN.insn_patches.json \
          --output recompiled/ \
          --chunk-lines 100000 \
          --code-end 0x10C2208 || {
          echo "ppu_lifter failed" >&2
          exit 1
        }
        ${python}/bin/python3 tools/post_lift.py recompiled || {
          echo "post_lift failed" >&2
          exit 1
        }
        ${python}/bin/python3 tools/trainer_post_lift.py recompiled \
          --bindings tools/native_bindings.json || {
          echo "trainer_post_lift failed" >&2
          exit 1
        }
        ${python}/bin/python3 tools/optimize_pdi_leaf.py || true
        ${python}/bin/python3 tools/optimize_pdi_leaves.py || true

        # Job-manager policy module (optional but stops "PM NOT LIFTED").
        ${python}/bin/python3 tools/lift_policy_module.py || {
          echo "lift_policy_module failed" >&2
          exit 1
        }

        echo "=== Pipeline complete ==="
      ''}
    '';

    nativeBuildInputs = [
      cmake
      ninja
      pkg-config
      python
      makeWrapper
      rpcs3
      p7zip
    ];
    buildInputs = [
      SDL2
      glslang
      spirv-cross
      vulkan-headers
      vulkan-loader
    ];

    # Scan EMAIN for embedded SPU images (Windows build_release.bat does the
    # same). Paths are filled in preConfigure once the source tree exists.
    cmakeFlags = [
      "-DPS3RECOMP_RSX_VULKAN=ON"
      "-DPS3RECOMP_VULKAN_INCLUDE_DIR=${lib.getDev vulkan-headers}/include"
      "-DCMAKE_BUILD_TYPE=Release"
      # The result targets x86-64-v3 (AVX2, FMA, BMI1/2, LZCNT, MOVBE, POPCNT,
      # F16C) for both the lifted PPU code and the lifted SPU code. Set them here
      # so the instruction set is fixed by the recipe and never follows the
      # machine that runs the build.
      "-DGT6_PPU_ARCH=V3"
      "-DGT6_SPU_SIMD=AVX2"
    ];

    preConfigure = lib.optionalString (generatedGameData == null) ''
      if [ ! -f game/EMAIN.ELF ]; then
        echo "preConfigure: game/EMAIN.ELF missing; cannot set PORT_SPU_INPUTS" >&2
        exit 1
      fi
      cmakeFlags+=" -DPORT_SPU_INPUTS=$PWD/game/EMAIN.ELF"
    '';

    postInstall = ''
      wrapProgram "$out/bin/GT6Recomp" \
        --prefix LD_LIBRARY_PATH : ${
          lib.makeLibraryPath [
            vulkan-loader
            SDL2
          ]
        }
    '';

    meta = {
      description = "WIP Linux Vulkan build of Project Grand Tourer Advanced (GT6 static recompilation)";
      homepage = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced";
      license = lib.licenses.unfree;
      platforms = [ "x86_64-linux" ];
      mainProgram = "GT6Recomp";
    };
  };

  updateScript = writeShellApplication {
    name = "update-project-grand-tourer-advanced";
    runtimeInputs = [
      cacert
      git
      nix
      nix-prefetch-git
      python3
    ];
    text = ''
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      exec ${python3}/bin/python3 ${./update.py} "$@"
    '';
  };

  # Runtime package: decrypt EMAIN for the store (separate from the lift so
  # launcher tweaks do not recompile), link the disc as game/dev_bdvd, and
  # launch with a writable XDG data dir for hdd0/hdd1 (same pattern as
  # gt5-recomp). An ELF path as first argument still overrides.
in
stdenvNoCC.mkDerivation {
  pname = "project-grand-tourer-advanced";
  inherit version;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  # EMAIN.ELF is a PS3 binary; host fixup must not patchelf/strip it.
  dontPatchELF = true;
  dontStrip = true;

  nativeBuildInputs = [
    rpcs3
    p7zip
    python
  ];

  installPhase = ''
        runHook preInstall

        share="$out/share/project-grand-tourer-advanced"
        mkdir -p "$share/game" "$share/seed" "$out/bin" "$out/libexec"

        echo "=== Decrypt EMAIN.SELF for runtime ==="
        mkdir -p "$TMPDIR/gamedata"
        if [ -d ${lib.escapeShellArg (toString gameFiles)} ]; then
          EMAIN_SELF="$(find ${lib.escapeShellArg (toString gameFiles)} -type f -name EMAIN.SELF -print -quit)"
          if [ -z "$EMAIN_SELF" ]; then
            echo "EMAIN.SELF not found in game dump" >&2
            exit 1
          fi
          cp "$EMAIN_SELF" "$TMPDIR/gamedata/EMAIN.SELF"
        else
          ISO_FILE=${lib.escapeShellArg (toString gameFiles)}
          ${lib.getExe p7zip} x "$ISO_FILE" \
            "PS3_GAME/USRDIR/EMAIN.SELF" -o"$TMPDIR/gamedata" || {
            echo "7z extraction failed" >&2
            exit 1
          }
          if [ ! -f "$TMPDIR/gamedata/PS3_GAME/USRDIR/EMAIN.SELF" ]; then
            echo "EMAIN.SELF not found after extraction" >&2
            exit 1
          fi
          mv "$TMPDIR/gamedata/PS3_GAME/USRDIR/EMAIN.SELF" "$TMPDIR/gamedata/EMAIN.SELF"
        fi

        export HOME="$TMPDIR/rpcs3home"
        mkdir -p "$HOME"
        printf '9FF234B190B48AFE5AD0D89BBC864724\n' | env TMPDIR=/tmp ${lib.getExe rpcs3} --decrypt \
          "$TMPDIR/gamedata/EMAIN.SELF" || true
        if [ ! -f "$TMPDIR/gamedata/EMAIN.elf" ]; then
          echo "RPCS3 SELF decryption failed: EMAIN.elf not produced" >&2
          exit 1
        fi
        cp "$TMPDIR/gamedata/EMAIN.elf" "$share/game/EMAIN.ELF"

        # Disc root is /dev_bdvd (gt6bces01893 merges GT.VOL.666xx -> GT.VOL).
        ln -s ${lib.escapeShellArg (toString gameFiles)} "$share/game/dev_bdvd"
        ln -s ${unwrapped}/bin/GT6Recomp "$out/libexec/GT6Recomp"

        echo "=== Seed PDIPFS from official 1.22 update ==="
        mkdir -p "$TMPDIR/gt6upd"
        ${python}/bin/python3 ${pkgExtract} ${lib.escapeShellArg (toString updatePkg)} "$TMPDIR/gt6upd" >/dev/null
        pdipfs="$(find "$TMPDIR/gt6upd" -type d -path '*/TPPS-01.22/PDIPFS' -print -quit)"
        if [ -z "$pdipfs" ]; then
          echo "1.22 update contains no TPPS-01.22/PDIPFS" >&2
          exit 1
        fi
        cp -a "$pdipfs" "$share/seed/PDIPFS"
        test -f "$share/seed/PDIPFS/K/4D" || {
          echo "seed PDIPFS missing K/4D" >&2
          exit 1
        }

        # Shebang must start at column 0 (this launcher is not wrapProgram'd).
        cat > "$out/bin/GT6Recomp" <<'LAUNCHER'
    #!${stdenvNoCC.shell}
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/project-grand-tourer-advanced"
    share="${placeholder "out"}/share/project-grand-tourer-advanced"
    mkdir -p "$data/hdd0/home/00000001/savedata" "$data/hdd1" "$data/dev_flash" "$data/hdd0/game"
    title="$data/hdd0/game/BCES01893"
    # Old launches symlinked the whole disc PS3_GAME; rebuild so PDIPFS can overlay.
    if [ -L "$title" ] || [ ! -e "$title/USRDIR/PDIPFS/K/4D" ]; then
      rm -rf "$title"
      mkdir -p "$title/USRDIR"
      for f in "$share/game/dev_bdvd/PS3_GAME"/*; do
        bn=$(basename "$f")
        if [ "$bn" != USRDIR ]; then
          ln -s "$f" "$title/$bn"
        fi
      done
      for f in "$share/game/dev_bdvd/PS3_GAME/USRDIR"/*; do
        ln -s "$f" "$title/USRDIR/$(basename "$f")"
      done
      ln -sfn "$share/seed/PDIPFS" "$title/USRDIR/PDIPFS"
    fi
    export PS3_VFS_ROOT="''${PS3_VFS_ROOT:-$share/game/dev_bdvd}"
    export PS3_HDD0_ROOT="''${PS3_HDD0_ROOT:-$data/hdd0}"
    export PS3_HDD1_ROOT="''${PS3_HDD1_ROOT:-$data/hdd1}"
    export PS3_DEV_FLASH="''${PS3_DEV_FLASH:-$data/dev_flash}"
    cd "$data"
    if [ "$#" -eq 0 ] || { [ "$#" -gt 0 ] && [ ! -f "$1" ]; }; then
      set -- "$share/game/EMAIN.ELF" "$@"
    fi
    exec "${placeholder "out"}/libexec/GT6Recomp" "$@"
    LAUNCHER
        chmod +x "$out/bin/GT6Recomp"

        runHook postInstall
  '';

  passthru = {
    inherit
      gameFiles
      unwrapped
      updateScript
      updatePkg
      ;
  };

  meta = unwrapped.meta;
}
