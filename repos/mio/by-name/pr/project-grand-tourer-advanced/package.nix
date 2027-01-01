{
  lib,
  clangStdenv,
  stdenvNoCC,
  fetchgit,
  fetchurl,
  fetchurlAria2,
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
  xvfb-run,
  xdotool,
  mesa,
  p7zip,
  openssl,
  gt6bces01893,
  gameFiles ? gt6bces01893,
  generatedGameData ? null,
  firmwarePrx ? null,
  mergedUsrdir ? null,
  buildMergedUsrdir ? false,
}:

let
  isLinux = stdenvNoCC.hostPlatform.isLinux;
  isDarwin = stdenvNoCC.hostPlatform.isDarwin;
  isx86_64 = stdenvNoCC.hostPlatform.isx86_64;

  version = "0.1.0-unstable-2026-12-31";
  src = fetchgit {
    url = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced.git";
    tag = "v20261231-1329";
    fetchSubmodules = true;
    hash = "sha256-cFBVl0yeMyufxW5Yqfb16gtTK71pkNwirCS8UwNhDDc=";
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
    hash = "sha256-R15ejOdCRniH4XTCzJkqQmhIuiobRXai2QpjArfhom8=";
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

  # RPCS3 is Linux-only in nixpkgs. On Darwin its SELF decryption is done by
  # GT5's ps3_unlock.py with the pinned RPCS3 key sources. The GT6 1.22 SELF is
  # NPDRM type 3, and GT6 uses the fixed klicensee 9FF234B1... rather than
  # NP_KLIC_FREE, so the script copy below uses that key.
  ps3UnlockSrc = fetchurl {
    name = "ps3_unlock.py";
    url = "https://raw.githubusercontent.com/MormonFTP-hub/gt5-recomp/1ed1abf1c95f4aa2fc27085a63c52a618ad3236e/GT5/scripts/ps3_unlock.py";
    hash = "sha256-qYxUxzgIwWBuvmqMqMadwU+SQU/GXyVrjECUe21VpC8=";
  };

  ps3KeyVaultCpp = fetchurl {
    name = "key_vault.cpp";
    url = "https://raw.githubusercontent.com/RPCS3/rpcs3/29108e1cb4dc884ff88295831aed790278b7e75b/rpcs3/Crypto/key_vault.cpp";
    hash = "sha256-BIsDrd5vedVk1QAq+qMvackLy27FuNxTW2MdylQX6NE=";
  };

  ps3KeyVaultH = fetchurl {
    name = "key_vault.h";
    url = "https://raw.githubusercontent.com/RPCS3/rpcs3/29108e1cb4dc884ff88295831aed790278b7e75b/rpcs3/Crypto/key_vault.h";
    hash = "sha256-figwqTASeriwKR4+lA31AynPSGt/t1Zv24Q4ZIlI9Uo=";
  };

  ps3Keys = stdenvNoCC.mkDerivation {
    name = "ps3-unlock-keys";
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;
    installPhase = ''
      mkdir -p "$out"
      ln -s ${ps3KeyVaultCpp} "$out/key_vault.cpp"
      ln -s ${ps3KeyVaultH} "$out/key_vault.h"
    '';
  };

  ps3Unlock = stdenvNoCC.mkDerivation {
    name = "ps3-unlock-gt6.py";
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;
    nativeBuildInputs = [ python3 ];
    installPhase = ''
      cp ${ps3UnlockSrc} "$out"
      chmod 755 "$out"
      ${python3}/bin/python3 - "$out" "${lib.getLib openssl}/lib/libcrypto.dylib" <<'PY'
      import sys
      from pathlib import Path
      path, libcrypto = sys.argv[1], sys.argv[2]
      p = Path(path)
      s = p.read_text()
      s = s.replace(
          'names = [path] if path else []',
          'names = [%r] + ([path] if path and not path.startswith("/usr/lib/") else [])' % libcrypto,
      )
      s = s.replace(
          'names += ["libcrypto.so.3", "libcrypto.so.1.1", "libcrypto.dylib"]',
          'names += ["libcrypto.so.3", "libcrypto.so.1.1"]',
      )
      s = s.replace(
          'klic = aes.ecb_decrypt(keys.arrays["NP_KLIC_KEY"], keys.arrays["NP_KLIC_FREE"])',
          'klic = aes.ecb_decrypt(keys.arrays["NP_KLIC_KEY"], bytes.fromhex("9FF234B190B48AFE5AD0D89BBC864724"))',
      )
      p.write_text(s)
      PY
    '';
  };

  firmware =
    if firmwarePrx != null then
      firmwarePrx
    else if isLinux && generatedGameData == null then
      linuxFirmwarePrx
    else
      null;

  firmwarePup = fetchurl {
    url = "http://dus01.ps3.update.playstation.net/update/ps3/image/us/2026_0318_a2b60b6ac1d2e49e230144345616927c/PS3UPDAT.PUP";
    hash = "sha256-FYRx/YNPjqgDYTa2qrQ82Gx7pz15yjDgrzwP4AAc82U=";
  };
  installFirmware = ''
    export XDG_CONFIG_HOME="$PWD/config" XDG_CACHE_HOME="$PWD/cache" XDG_DATA_HOME="$PWD/data"
    export LC_ALL=C.UTF-8 TMPDIR=/tmp
    mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
    # RPCS3 requires its installer dialog even with an explicit --installfw.
    xvfb-run -a bash -eu -s -- "$src" <<'INSTALL_FIRMWARE'
      rpcs3 --installfw "$1" &
      installer=$!
      trap 'kill "$installer" 2>/dev/null || true; wait "$installer" 2>/dev/null || true' EXIT
      dialog=$(timeout 45 xdotool search --sync --onlyvisible --limit 1 --name "^RPCS3 Firmware Installer$")
      xdotool windowfocus "$dialog" key alt+y
      for ((attempt = 0; attempt < 90; attempt++)); do
        if grep -aq "Successfully installed PS3 firmware" "$XDG_CACHE_HOME/rpcs3/RPCS3.log"; then
          exit 0
        fi
        kill -0 "$installer"
        sleep 1
      done
      echo "RPCS3 did not finish installing firmware 4.93" >&2
      exit 1
    INSTALL_FIRMWARE
  '';

  linuxFirmwarePrx = stdenvNoCC.mkDerivation {
    name = "gt6-libsre-4.93.prx";
    src = firmwarePup;
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;
    nativeBuildInputs = [
      rpcs3
      xvfb-run
      xdotool
    ];
    installPhase = ''
      runHook preInstall
      ${lib.removeSuffix "\n" installFirmware}
      cp "$XDG_CONFIG_HOME/rpcs3/dev_flash/sys/external/libsre.sprx" .
      rpcs3 --decrypt "$PWD/libsre.sprx"
      cp libsre.prx "$out"
      runHook postInstall
    '';
  };

  firmwareImage =
    if firmware == null then
      null
    else
      stdenvNoCC.mkDerivation {
        name = "gt6-libsre-4.93-image";
        dontUnpack = true;
        dontConfigure = true;
        dontBuild = true;
        nativeBuildInputs = [ python ];
        installPhase = ''
          runHook preInstall
          cp ${firmware} libsre.prx
          echo "9e7ee6edc99b1d372686cf927b883b18f19ed4d32d1faf35e214cca4ae0737b6  libsre.prx" | sha256sum -c
          python3 ${src}/ps3recomp/tools/lift_prx.py libsre.prx --base 0x30000000 --output "$out"
          echo "088bd13689c4980d063c7188631a5904be4bfa510620ef539ffb987985e660ba  $out/libsre_image.bin" | sha256sum -c
          cp libsre.prx "$out"
          runHook postInstall
        '';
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
    patches = [
      ./linux-port.patch
    ]
    ++ lib.optional isLinux ./vulkan-surface-formats.patch
    ++ lib.optional isDarwin ./darwin-port.patch;

    postPatch = ''
      ${lib.optionalString isLinux ''
        # Newer upstream (2026-12-18) added Windows-only helpers (mouse injection,
        # upscaler bridge, SHDS scanner) that use Win32 file/cursor APIs. Provide
        # inert POSIX stubs for them so the Linux port still builds; the features
        # stay disabled on Linux (they are optional and Windows-only upstream).
        cat ${./gt6-posix-stubs.inc} >> src/gt6_posix_compat.h
      ''}

      ${lib.optionalString isDarwin ''
        # Darwin uses the same POSIX source tree as Linux; provide the same inert
        # Win32 stubs (mouse/upscaler/SHDS helpers, CPU-set queries, etc.).
        cat ${./gt6-posix-stubs.inc} >> src/gt6_posix_compat.h
      ''}

      ${lib.optionalString isDarwin ''
        # Upstream now declares the D3D12-named RSX backend unconditionally;
        # on macOS alias those names to ps3recomp's Metal backend.
        ${python3}/bin/python3 - <<'PY'
        import textwrap
        from pathlib import Path
        p = Path("src/main.cpp")
        s = p.read_text()
        old = "\n".join([
        '#ifdef _WIN32',
        'extern "C" int  rsx_d3d12_backend_init(uint32_t w, uint32_t h, const char* title);',
        'extern "C" void rsx_d3d12_backend_present(void);',
        'extern "C" int  rsx_d3d12_backend_pump_messages(void);',
        ]) + "\n"
        new = "\n".join([
        '#if defined(_WIN32) || defined(__APPLE__)',
        '#ifndef __APPLE__',
        'extern "C" int  rsx_d3d12_backend_init(uint32_t w, uint32_t h, const char* title);',
        'extern "C" void rsx_d3d12_backend_present(void);',
        'extern "C" int  rsx_d3d12_backend_pump_messages(void);',
        '#else',
        'extern "C" int  rsx_metal_backend_init(uint32_t w, uint32_t h, const char* title);',
        'extern "C" void rsx_metal_backend_present(void);',
        'extern "C" int  rsx_metal_backend_pump_messages(void);',
        '#  define rsx_d3d12_backend_init          rsx_metal_backend_init',
        '#  define rsx_d3d12_backend_present       rsx_metal_backend_present',
        '#  define rsx_d3d12_backend_pump_messages rsx_metal_backend_pump_messages',
        '#endif',
        ]) + "\n"
        assert old in s, "backend declaration block not found"
        p.write_text(s.replace(old, new, 1))
        PY
      ''}
      ${lib.optionalString isDarwin ''
        # gt6_vspu_executor.cpp uses x86 SSE intrinsics only in the AVX2/FMA
        # path, but includes immintrin.h and defines SavedFP unconditionally.
        ${python3}/bin/python3 - <<'PY'
        from pathlib import Path
        p = Path("src/gt6_vspu_executor.cpp")
        s = p.read_text()
        s = s.replace("#include <immintrin.h>", "#if defined(__x86_64__) || defined(__i386__) || defined(_M_X64)\n#include <immintrin.h>\n#endif", 1)
        s = s.replace("                    _mm_pause();", "                    #if defined(__x86_64__) || defined(_M_X64)\n                    _mm_pause();\n                    #else\n                    __builtin_arm_yield();\n                    #endif", 1)
        old = "struct SavedFP {\n    const unsigned original=_mm_getcsr();\n    ~SavedFP() { _mm_setcsr(original); }\n};"
        new = "#if defined(__FMA__) && defined(__AVX2__)\nstruct SavedFP {\n    const unsigned original=_mm_getcsr();\n    ~SavedFP() { _mm_setcsr(original); }\n};\n#else\nstruct SavedFP {\n    SavedFP() {}\n    ~SavedFP() {}\n};\n#endif"
        assert old in s, "SavedFP block not found"
        p.write_text(s.replace(old, new, 1))
        PY
      ''}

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

      # Real sys_lwcond wait/signal (GT6 uses lwcond to gate a worker thread
      # on a stack-allocated object; the old poll-style wait let the caller
      # reuse that stack and deadlock). Also hardens lwmutex unlock.
      patch -d ps3recomp -p1 --forward --silent \
        < ${./ps3recomp-lwcond-enable-linux.patch}

      ${lib.optionalString isDarwin ''
        # The SPU gate globals live inside the AVX2 float path; arm64 builds
        # need them outside the per-arch branch too.
        patch -d ps3recomp -p1 --forward --silent \
          < ${./ps3recomp-arm64-spu-globals.patch}

        # Upstream defines SPU_SHUFB_INLINE only inside the SSE4.1/scalar
        # branches; the NEON branch also uses it, so define it before the
        # architecture branches on arm64.
        patch -d ps3recomp -p1 --forward --silent \
          < ${./ps3recomp-arm64-spu-shufb-inline.patch}
      ''}
      ${lib.optionalString isDarwin ''
        # The generated owner-aux projection check uses x86 SSE intrinsics;
        # use an equivalent scalar test on arm64.
        patch -p1 --forward --silent < ${./gt6_owner_aux_arm64.patch}
      ''}

      # The runner builds its folder paths with the Windows separator; a POSIX
      # start then asks for a file named "game\EMAIN.ELF". Use the host separator
      # and look in the launch directory first (the store path is read-only).
      patch -p1 --forward --silent < ${./main-posix-paths.patch}

      # Prefer disc PARAM.SFO under PS3_VFS_ROOT so HDD0 can be saves-only.
      patch -p1 --forward --silent < ${./stubs-param-sfo-vfs.patch}

      # Jobmod lifts pull in gt6_native_a8dec1.c (MSVC <intrin.h> / Interlocked*).
      patch -p1 --forward --silent < ${./gt6_native_a8dec1-linux.patch}

      # The movie-post path uses a Windows-only D3D11 converter; on Linux use a
      # no-op stub so the SPU fallback is always taken.
      cp ${./gt6_movie_gpu.h} src/gt6_movie_gpu.h
      patch -p0 --forward --silent < ${./gt6_movie_post-linux.patch}

      ${lib.optionalString (generatedGameData != null) ''
        # Use pre-lifted game data provided by the caller. prx_src is optional:
        # without it, empty libsre tables are linked (SPURS stays in the interpreter).
        cp -a ${generatedGameData}/recompiled/. recompiled/
        if [ -d ${generatedGameData}/prx_src ]; then
          cp -a ${generatedGameData}/prx_src/. prx_src/
        fi
      ''}

      ${lib.optionalString (firmwareImage != null) ''
        mkdir -p game/firmware prx_src/libsre
        cp ${firmwareImage}/libsre.prx game/firmware/
        python3 - ${firmwareImage}/libsre_imports.json > libsre-hle-stubs.json <<'PY'
        import json
        import sys

        with open(sys.argv[1]) as imports:
            libraries = json.load(imports)
        json.dump([
            {"nid": nid, "stub": stub}
            for library in libraries.values()
            for nid, stub in library.items()
        ], sys.stdout)
        PY
        python3 ps3recomp/tools/ppu_lifter.py ${firmwareImage}/libsre_image.bin \
          --raw --base 0x30000000 --functions ${firmwareImage}/libsre_functions.json \
          --symbol-prefix libsre_ --hle-stubs libsre-hle-stubs.json --output prx_src/libsre/
        python3 ps3recomp/tools/prx_exports.py game/firmware/libsre.prx \
          --symbol libsre --out prx_src/libsre/libsre_exports.c
      ''}

      # Sampler stubs are always required on Linux (ppu_loader nests them under
      # _WIN32). Empty libsre tables are only linked when the PRX lift is skipped.
      cp ${./gt6_linux_stubs.h} src/gt6_linux_stubs.h
      if [ ! -f prx_src/libsre/libsre_exports.c ]; then
        printf '\n#define GT6_LINUX_LIBSRE_STUBS\n#include "gt6_linux_stubs.h"\n' >> src/main.cpp
      else
        printf '\n#include "gt6_linux_stubs.h"\n' >> src/main.cpp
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

        # 2. Decrypt EMAIN.SELF -> EMAIN.elf.
        echo "--- Step 2: Decrypt EMAIN.SELF ---"
        ${lib.optionalString isLinux ''
          # RPCS3 carries the SELF decryption keys; no firmware is needed for
          # APP-type SELFs (it prints "Missing Firmware" but succeeds).
          export HOME="$TMPDIR/rpcs3home"
          mkdir -p "$HOME"
          printf '9FF234B190B48AFE5AD0D89BBC864724\n' | env TMPDIR=/tmp ${lib.getExe rpcs3} --decrypt \
            "$TMPDIR/gamedata/EMAIN.SELF" || true
        ''}
        ${lib.optionalString isDarwin ''
          ${python}/bin/python3 ${ps3Unlock} eboot "$TMPDIR/gamedata/EMAIN.SELF" \
            "$TMPDIR/gamedata/EMAIN.elf" --keys-dir ${ps3Keys} --offline || {
            echo "SELF decryption failed: EMAIN.elf not produced" >&2
            exit 1
          }
        ''}
        if [ ! -f "$TMPDIR/gamedata/EMAIN.elf" ]; then
          echo "SELF decryption failed: EMAIN.elf not produced" >&2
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
        # insn-patches (tools/rpcs3_patches.py). Unlock FPS is not in the
        # BCES01893 01.22 patch.yml, but post_lift.py still keys on the lifter's
        # g_gt6p_unlock_fps form of the two scene-interval immediates
        # (li r0,1 / li r0,2 -> li r0,0), so append those entries by hand.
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
            entries.append({'addr': addr, 'orig': orig, 'new': '0x38000000',
                            'guard': 'g_gt6p_unlock_fps',
                            'note': 'GT6 scene interval routing (post_lift)'});
        json.dump(d, open(p, 'w'), indent=1)
        PY
        # Declare WANT guards that the current patch.yml may not emit yet.
        ${python}/bin/python3 - <<'PY'
        import re
        p = 'src/gt6_patches.inc'
        s = open(p).read()
        for _g in ('g_gt6p_exposure_scale_fix', 'g_gt6p_no_dof',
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

        # WWS SPU job modules (C0DEC0DE images in EMAIN). Without these, SPURS
        # overlay residency never matches and graphics jobs stall with
        # "dispatch MISS" / draws=0. entry_hints.json (from an RPCS3 SPU cache via
        # tools/spu_cache_hints.py) is optional: indirect-only entries stay
        # interpreted until that file is supplied beside spu_jobs/.
        echo "--- Lift SPU job modules ---"
        jobmod_args=(
          --engine-elf game/EMAIN.ELF
          --engine-zero-base
          --out spu_jobs
          --symbol-prefix gt6
        )
        if [ -f spu_jobs/entry_hints.json ]; then
          jobmod_args+=(--entry-hints spu_jobs/entry_hints.json)
        fi
        ${python}/bin/python3 ps3recomp/tools/lift_jobmods.py "''${jobmod_args[@]}" || {
          echo "lift_jobmods failed" >&2
          exit 1
        }
        test -f spu_jobs/jobmods_register.c -a -f spu_jobs/jobmods_manifest.json || {
          echo "lift_jobmods produced no jobmods_register.c / jobmods_manifest.json" >&2
          exit 1
        }

        # Job-manager policy module. Overlay registration alone is not enough:
        # cellSpurs's HLE kernel resolves PMs by FNV-1a fingerprint and skips
        # every workload with "PM NOT LIFTED" when the fingerprint is absent.
        echo "--- Lift SPU policy module ---"
        ${python}/bin/python3 tools/lift_policy_module.py || {
          echo "lift_policy_module failed" >&2
          exit 1
        }
        ${python}/bin/python3 - <<'PY'
        # cellSpurs resolves PMs by FNV-1a of the full 0x2F80-byte image; overlay
        # registration alone leaves every workload as "PM NOT LIFTED".
        import struct
        from pathlib import Path

        root = Path(".").resolve()
        elf = (root / "game/EMAIN.ELF").read_bytes()
        ea, size, entry, image_id = 0x014EAA80, 0x2F80, 0x2BC8, 300
        phoff = struct.unpack_from(">Q", elf, 0x20)[0]
        phentsize, phnum = struct.unpack_from(">HH", elf, 0x36)
        off = None
        for i in range(phnum):
            p = phoff + i * phentsize
            if struct.unpack_from(">I", elf, p)[0] != 1:
                continue
            p_offset, p_vaddr = struct.unpack_from(">QQ", elf, p + 8)
            p_filesz = struct.unpack_from(">Q", elf, p + 0x20)[0]
            if p_vaddr <= ea < p_vaddr + p_filesz:
                off = p_offset + (ea - p_vaddr)
                break
        if off is None:
            raise SystemExit("PM EA 0x%08X not in any PT_LOAD" % ea)
        pm = elf[off : off + size]
        if len(pm) != size:
            raise SystemExit("short PM read")
        h = 1469598103934665603
        for b in pm:
            h ^= b
            h = (h * 1099511628211) & 0xFFFFFFFFFFFFFFFF
        fn = "gt6_pm_spu_func_%08X" % entry
        reg = root / "spu_policy/policy_register.c"
        text = reg.read_text()
        marker = "spu_workload_register_img(0x%016XULL" % h
        if marker not in text:
            if '#include "spu_workload.h"' not in text:
                text = text.replace(
                    '#include "spu_overlay_residency.h"\n',
                    '#include "spu_overlay_residency.h"\n#include "spu_workload.h"\n',
                    1,
                )
            if ("extern void %s(spu_context*);" % fn) not in text:
                text = text.replace(
                    "extern void gt6_pm_spu_recomp_register(void);",
                    "extern void gt6_pm_spu_recomp_register(void);\n"
                    "extern void %s(spu_context*);" % fn,
                    1,
                )
            needle = "    if (!spu_overlay_register_verified_subregion("
            insert = (
                "    /* HLE kernel looks up PMs by fingerprint, not overlay EA. */\n"
                "    spu_workload_register_img(0x%016XULL, %s, %d, \"gt6_pm\");\n"
                % (h, fn, image_id)
            )
            if needle not in text:
                raise SystemExit("policy_register.c: cannot find overlay registration site")
            text = text.replace(needle, insert + needle, 1)
            reg.write_text(text)
        print("PM fingerprint 0x%016X registered as %s (image %d)" % (h, fn, image_id))
        PY

        # SGX audio codec/DSP jobs (from EMAIN). The independent JobChain policy
        # needs game/firmware/libsre.prx; stub that piece when firmware is absent.
        echo "--- Lift SGX audio modules ---"
        ${python}/bin/python3 - <<'PY'
        import sys
        from pathlib import Path
        sys.path.insert(0, "tools")
        sys.path.insert(0, "ps3recomp/tools")
        import lift_audio_module as A
        if not Path("game/firmware/libsre.prx").is_file():
            A.lift_audio_pm = lambda: print(
                "lift_audio_pm skipped: game/firmware/libsre.prx not present",
                flush=True,
            )
        sys.argv = ["lift_audio_module.py"]
        A.main()
        PY
        test -f spu_audio/audio_register.c || {
          echo "lift_audio_module produced no audio_register.c" >&2
          exit 1
        }

        # Optional AVX2/FMA PDI leaf transforms. They pin code_end=89744 for
        # jobmod_9039b3cc346b; that bound only appears once entry_hints.json
        # extends the static reachability scan. Gate on the pin, then fail hard.
        if ${python}/bin/python3 -c '
        import json, sys
        m = next(x for x in json.load(open("spu_jobs/jobmods_manifest.json"))
                 if x["name"] == "jobmod_9039b3cc346b_e0030")
        sys.exit(0 if m.get("code_end") == 89744 else 1)
        '; then
          ${python}/bin/python3 tools/optimize_pdi_leaf.py || {
            echo "optimize_pdi_leaf failed" >&2
            exit 1
          }
          ${python}/bin/python3 tools/optimize_pdi_leaves.py || {
            echo "optimize_pdi_leaves failed" >&2
            exit 1
          }
        else
          echo "PDI leaf opts skipped: jobmod_9039b3cc346b code_end pin needs entry_hints.json" >&2
        fi

        echo "=== Pipeline complete ==="
      ''}
      ${lib.optionalString isDarwin ''
        # Guard every remaining immintrin.h include so the x86-only header is
        # not pulled into arm64 translation units (many are added by upstream
        # patches after the earlier Darwin edits).
        ${python3}/bin/python3 - <<'PY'
        from pathlib import Path
        for root in ("src", "ps3recomp", "third_party"):
            base = Path(root)
            if not base.exists():
                continue
            for path in base.rglob("*"):
                if not path.is_file():
                    continue
                if path.suffix not in {".c", ".cc", ".cpp", ".cxx", ".h", ".hpp", ".hh"}:
                    continue
                try:
                    text = path.read_text()
                except UnicodeDecodeError:
                    continue
                replacement = "#if defined(__x86_64__) || defined(__i386__) || defined(_M_X64) || defined(_M_IX86)\n#include <immintrin.h>\n#endif"
                updated = text.replace("#include <immintrin.h>", replacement)
                if updated != text:
                    path.write_text(updated)

        # gt6_native_cull.c has an SSE fallback in its #else branch. On arm64
        # that branch must keep only the no-op dummy functions.
        path = Path("src/gt6_native_cull.c")
        text = path.read_text()
        text = text.replace("#else\nstatic inline void nc_decode_group", "#else\n#if defined(__x86_64__) || defined(__i386__) || defined(_M_X64) || defined(_M_IX86)\nstatic inline void nc_decode_group", 1)
        marker = "int gt6_native_cull_13d20(spu_context* ctx) { (void)ctx; return 0; }"
        text = text.replace(marker, "#endif\n" + marker, 1)
        path.write_text(text)

        # Darwin does not support weak aliases; provide an equivalent weak
        # function instead.
        path = Path("src/gt6_native_smoothmesh.c")
        text = path.read_text()
        old_alias = 'extern int rsx_live_draw_get_auto_smooth_lod_cap_0242(void) __attribute__((weak, alias("gt6_sm_auto_lod_cap_stub_0242")));'
        new_alias = '__attribute__((weak)) int rsx_live_draw_get_auto_smooth_lod_cap_0242(void) { return gt6_sm_auto_lod_cap_stub_0242(); }'
        assert old_alias in text
        path.write_text(text.replace(old_alias, new_alias, 1))
        PY
      ''}

    '';

    nativeBuildInputs = [
      cmake
      ninja
      pkg-config
      python
      makeWrapper
      p7zip
    ]
    ++ lib.optional isLinux rpcs3;
    buildInputs = [
      SDL2
      glslang
      spirv-cross
    ]
    ++ lib.optional isLinux vulkan-headers
    ++ lib.optional isLinux vulkan-loader;

    # Scan EMAIN for embedded SPU images (Windows build_release.bat does the
    # same). Paths are filled in preConfigure once the source tree exists.
    cmakeFlags = [
      "-DCMAKE_BUILD_TYPE=Release"
    ]
    ++ lib.optional isLinux "-DPS3RECOMP_RSX_VULKAN=ON"
    ++ lib.optional isLinux "-DPS3RECOMP_VULKAN_INCLUDE_DIR=${lib.getDev vulkan-headers}/include"
    # The result targets x86-64-v3 (AVX2, FMA, BMI1/2, LZCNT, MOVBE, POPCNT,
    # F16C) for both the lifted PPU code and the lifted SPU code. Set them here
    # so the instruction set is fixed by the recipe and never follows the
    # machine that runs the build. arm64 uses the portable NEON/scalar paths.
    ++ lib.optionals isx86_64 [
      "-DGT6_PPU_ARCH=V3"
      "-DGT6_SPU_SIMD=AVX2"
    ]
    ++ lib.optionals isDarwin [
      "-DGT6_PPU_ARCH=OFF"
      "-DGT6_SPU_SIMD=OFF"
    ];

    preConfigure = lib.optionalString (generatedGameData == null) ''
      if [ ! -f game/EMAIN.ELF ]; then
        echo "preConfigure: game/EMAIN.ELF missing; cannot set PORT_SPU_INPUTS" >&2
        exit 1
      fi
      cmakeFlagsArray+=("-DPORT_SPU_INPUTS=$PWD/game/EMAIN.ELF${
        lib.optionalString (firmwareImage != null) ";$PWD/game/firmware/libsre.prx"
      }")
    '';

    postInstall = ''
      wrapProgram "$out/bin/GT6Recomp" \
        ${lib.optionalString isLinux ''
          --prefix LD_LIBRARY_PATH : ${
            lib.makeLibraryPath [
              vulkan-loader
              SDL2
            ]
          }
        ''} \
        ${lib.optionalString isDarwin ''
          --prefix DYLD_LIBRARY_PATH : ${
            lib.makeLibraryPath [
              SDL2
            ]
          }
        ''}
    '';

    meta = {
      description = "WIP Vulkan/Metal build of Project Grand Tourer Advanced (GT6 static recompilation)";
      homepage = "https://github.com/PrimeTimerer/Project-Grand-Tourer-Advanced";
      license = lib.licenses.unfree;
      platforms = [
        "x86_64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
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

  preparedUsrdir =
    if mergedUsrdir != null then
      mergedUsrdir
    else if isLinux && buildMergedUsrdir then
      stdenvNoCC.mkDerivation {
        name = "gt6-bces01893-01.22-merged-usrdir";
        src = firmwarePup;
        dontUnpack = true;
        dontConfigure = true;
        dontBuild = true;
        dontFixup = true;
        nativeBuildInputs = [
          python
          rpcs3
          xvfb-run
          xdotool
        ];
        installPhase = ''
          runHook preInstall
          disc=${lib.escapeShellArg (toString gameFiles)}
          test -f "$disc/PS3_GAME/USRDIR/EBOOT.BIN"
          hdd="$PWD/hdd0"
          title="$hdd/game/BCES01893"
          mkdir -p "$title" "$hdd/home/00000001"
          cp ${pkgExtract} extract-pkg.py
          for pkg in ${
            lib.concatStringsSep " " (
              map fetchurlAria2 (builtins.fromJSON (builtins.readFile ./update-packages.json)) ++ [ updatePkg ]
            )
          }; do
            echo "Staging $(basename "$pkg")"
            python3 extract-pkg.py "$pkg" "$title" >/dev/null
          done

          ${installFirmware}
          config="$XDG_CONFIG_HOME/rpcs3"
          test -s "$config/dev_flash/vsh/etc/version.txt"
          printf '/dev_hdd0/: %s/\n/dev_flash/: %s/dev_flash/\n' "$hdd" "$config" > "$config/vfs.yml"
          printf 'BCES01893: %s/\n' "$disc" > "$config/games.yml"
          # GT6 can desynchronize the RSX FIFO during installation.
          sed -i \
            -e '/^Video:/,/^[^ ]/s/^  Renderer:.*/  Renderer: Vulkan/' \
            -e 's/Renderer: Cubeb/Renderer: "Null"/' \
            -e 's/RSX FIFO Fetch Accuracy:.*/RSX FIFO Fetch Accuracy: Ordered \& Atomic/' \
            -e 's/Driver Wake-Up Delay: 0/Driver Wake-Up Delay: 200/' \
            "$config/config.yml"
          export VK_DRIVER_FILES="${mesa}/share/vulkan/icd.d/lvp_icd.x86_64.json"
          xvfb-run -a -s '-screen 0 1280x720x24' \
            python3 ${./merge-updates.py} "$disc" "$title/USRDIR" merge.log
          mkdir -p "$out"
          mv "$title/USRDIR/PDIPFS" "$out/"
          runHook postInstall
        '';
      }
    else
      null;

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
  # EMAIN.ELF is a PS3 binary and the launcher already has a store shebang;
  # host fixup must not try to patchelf/strip anything here.
  dontPatchELF = true;
  dontStrip = true;
  dontFixup = true;

  nativeBuildInputs = [
    p7zip
    python
  ]
  ++ lib.optional isLinux rpcs3;

  installPhase = ''
    runHook preInstall

    share="$out/share/project-grand-tourer-advanced"
    mkdir -p "$share/game" "$share/seed" "$out/bin"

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

    ${lib.optionalString isLinux ''
      export HOME="$TMPDIR/rpcs3home"
      mkdir -p "$HOME"
      printf '9FF234B190B48AFE5AD0D89BBC864724\n' | env TMPDIR=/tmp ${lib.getExe rpcs3} --decrypt \
        "$TMPDIR/gamedata/EMAIN.SELF" || true
    ''}
    ${lib.optionalString isDarwin ''
      ${python}/bin/python3 ${ps3Unlock} eboot "$TMPDIR/gamedata/EMAIN.SELF" \
        "$TMPDIR/gamedata/EMAIN.elf" --keys-dir ${ps3Keys} --offline || {
        echo "SELF decryption failed: EMAIN.elf not produced" >&2
        exit 1
      }
    ''}
    if [ ! -f "$TMPDIR/gamedata/EMAIN.elf" ]; then
      echo "SELF decryption failed: EMAIN.elf not produced" >&2
      exit 1
    fi
    cp "$TMPDIR/gamedata/EMAIN.elf" "$share/game/EMAIN.ELF"

    ${
      if preparedUsrdir != null then
        ''
          test -f ${preparedUsrdir}/PDIPFS/K/4D
          test ! -e ${preparedUsrdir}/UPDATING
          test ! -e ${preparedUsrdir}/update.txt
          if compgen -G '${preparedUsrdir}/TPPS-*' >/dev/null; then
            echo "mergedUsrdir still contains pending GT6 updates" >&2
            exit 1
          fi
          # A raw 1.22 PKG also has K/4D, but its startup script is a delta.
          startupScript=${preparedUsrdir}/PDIPFS/9/7L/90
          if [ ! -s "$startupScript" ] || cmp -s -n 8 <(printf BSDIFF40) "$startupScript"; then
            echo "prepared GT6 data is missing the merged 1.22 startup script" >&2
            exit 1
          fi
          ln -s ${preparedUsrdir}/PDIPFS "$share/seed/PDIPFS"
        ''
      else
        ''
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
        ''
    }

    # Shebang must start at column 0 (this launcher is not wrapProgram'd).
    # Readonly game bytes stay in the nix store (VFS dump + PS3_USRDIR_OVERLAY
    # for PDIPFS). HOME only holds writable saves — no copies or symlinks of
    # PARAM.SFO / PDIPFS / GT.VOL.
    cat > "$out/bin/GT6Recomp" <<'LAUNCHER'
    #!${stdenvNoCC.shell}
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/project-grand-tourer-advanced"
    share="${placeholder "out"}/share/project-grand-tourer-advanced"
    dump=${lib.escapeShellArg (toString gameFiles)}
    mkdir -p "$data/hdd0/home/00000001/savedata" "$data/hdd0/game/BCES01893/USRDIR" \
      "$data/hdd1" "$data/dev_flash"
    export PS3_VFS_ROOT="''${PS3_VFS_ROOT:-$dump}"
    export PS3_HDD0_ROOT="''${PS3_HDD0_ROOT:-$data/hdd0}"
    export PS3_HDD1_ROOT="''${PS3_HDD1_ROOT:-$data/hdd1}"
    export PS3_DEV_FLASH="''${PS3_DEV_FLASH:-$data/dev_flash}"
    ${lib.optionalString (firmwareImage != null) ''
      export GT6_PRX_DIR="''${GT6_PRX_DIR:-${firmwareImage}}"
    ''}
    export PS3_USRDIR_OVERLAY="''${PS3_USRDIR_OVERLAY:-$share/seed}"
    ${lib.optionalString isLinux ''
      # ps3recomp's Vulkan backend renders offscreen and only opens an SDL
      # window when asked; guest programs make the register-file draw engine
      # the path (without them it is the flat-colour fixed-function path).
      mkdir -p "$data/shadercache"
      export PS3RECOMP_VK_WINDOW="''${PS3RECOMP_VK_WINDOW:-1}"
      export PS3RECOMP_VK_GUEST_PROGRAMS="''${PS3RECOMP_VK_GUEST_PROGRAMS:-1}"
      export PS3RECOMP_SPIRV_CACHE="''${PS3RECOMP_SPIRV_CACHE:-$data/shadercache}"
    ''}
    cd "$data"
    if [ "$#" -eq 0 ] || { [ "$#" -gt 0 ] && [ ! -f "$1" ]; }; then
      set -- "$share/game/EMAIN.ELF" "$@"
    fi
    exec ${lib.escapeShellArg "${unwrapped}/bin/GT6Recomp"} "$@"
    LAUNCHER
    chmod +x "$out/bin/GT6Recomp"

    runHook postInstall
  '';

  passthru = {
    inherit
      gameFiles
      firmwareImage
      preparedUsrdir
      unwrapped
      updateScript
      updatePkg
      ;
  };

  meta = unwrapped.meta;
}
