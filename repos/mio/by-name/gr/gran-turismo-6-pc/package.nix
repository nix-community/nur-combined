{
  lib,
  stdenv,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  makeWrapper,
  bubblewrap,
  util-linux,
  coreutils,
  makeDesktopItem,
  copyDesktopItems,
  writeShellApplication,
  python3,
  makeFontsConf,
  dejavu_fonts,
  cacert,
  curl,
  jq,
  git,
  nix,
  nixfmt,
  rpcs3,
  SDL2,
  sdl3,
  vulkan-loader,
  xdg-user-dirs,
  gt6bces01893,
  # Disc dump / folder used to install the EU update chain into the seed during
  # the Nix build. Override with null to skip game-update installation (firmware
  # + bundled PKG downloads + patches still run).
  gameFiles ? gt6bces01893,
}:

let
  version = "1.2";

  # Sony's current PS3 system software. The launcher normally downloads this
  # from Sony, but the PUP is pulled at build time so first-run setup does not
  # depend on the update server still hosting the image. Sony deletes old
  # firmware URLs, so re-pin this URL and hash when the update list moves.
  ps3FirmwareVersion = "4.93";
  ps3Firmware = fetchurl {
    name = "PS3UPDAT.PUP";
    url = "http://dus01.ps3.update.playstation.net/update/ps3/image/us/2026_0318_a2b60b6ac1d2e49e230144345616927c/PS3UPDAT.PUP";
    hash = "sha256-FYRx/YNPjqgDYTa2qrQ82Gx7pz15yjDgrzwP4AAc82U=";
  };

  # Keep this revision pinned even though src uses a tag-like version: the
  # emulator patches are fetched from the same revision and must move with it.
  sourceRev = "4c5be98bbf367464bc817ba12d317a3f60200f75";

  src = fetchFromGitHub {
    owner = "Mabec-games";
    repo = "Gran-Turismo-6-PC";
    rev = sourceRev;
    hash = "sha256-+9dtyi1RdsvvVloKgCeJwjVPK6Lu/5zA45qqd5zGnfc=";
  };

  # The launcher itself does not emulate PS3 hardware. Upstream builds RPCS3
  # from this pinned revision with the patches below; keep the revision here so
  # both halves of the source build stay in sync.
  rpcs3Rev = "0ca5eb0efe50ec4e8aa07892ab86d57842246eb4";

  # Upstream publishes these patches in its own repository. Fetch each one by
  # the pinned source revision instead of vendoring a mutable copy here.
  gt6Patch =
    name: hash:
    fetchurl {
      inherit name hash;
      url = "https://raw.githubusercontent.com/Mabec-games/Gran-Turismo-6-PC/${sourceRev}/emulator/gt6-patches/${name}";
    };

  gt6Patches = [
    (gt6Patch "01-rt-reload-race.diff" "sha256-84bZDr45gQcdNb/mkPUS5GqGugxNf4rvHQ+7psLl04M=")
    (gt6Patch "02-blit-reprotect.diff" "sha256-UIbys/bdl0lhx3MTnY0tenGqrbEDrI5mfiQnhaqUyMA=")
    (gt6Patch "03-vdec-intro-skip-crash.diff" "sha256-bwFApGkadX0BU8fXxdwG/xtKYJqOkJ9/B75x71X9t8k=")
    (gt6Patch "04-savestate-keeps-config.diff" "sha256-iIcJEYYR1gx+7FCW/269svUJBeGz0BGcasW0MXZgMFE=")
    (gt6Patch "05-savestate-pending-sysutil.diff" "sha256-lMpODjL2iEpUKNc2/smyWUsk6PuJ7+4jW+Ty02nnyyU=")
    (gt6Patch "06-usercmd-no-drain-stall.diff" "sha256-4ZX6Mvcb9klpTgDJ7ETibl0L5+iP6GGl7d/WuNua72s=")
    (gt6Patch "07-gt6-theme-and-memlock.diff" "sha256-8PjkoqE6cRguoYfHL3D3wWEEWGBPEGOIBOHW/R1MoWA=")
    (gt6Patch "08-startup-dialog-steps.diff" "sha256-xK+QFQVsVauTjEYnFBm4z6X4zIXqlumWL2PFhQ1L2kc=")
    (gt6Patch "09-g27-prefer-emulated-over-passthrough.diff" "sha256-YV9xRePlsMrACOOLCFW7nIkW0AbIKxh7Ax/0DF3Zayw=")
    (gt6Patch "10-fp-lrp-native-half-cast.diff" "sha256-YjOTWpFGrU1kPAJv6s4X6ZvbUhKCVZbadbFvoAZhYuY=")
  ];

  rpcs3Gt6 = rpcs3.overrideAttrs (_: {
    pname = "rpcs3-gt6";
    version = "0.0.43-unstable-2026-11-25";

    src = fetchFromGitHub {
      owner = "RPCS3";
      repo = "rpcs3";
      rev = rpcs3Rev;
      hash = "sha256-kYgtZlhtC8VhNU+y/RDuaBOaPl4zewgFQd9IzsC5sqA=";
      postCheckout = ''
        cd $out/3rdparty
        git submodule update --init \
          fusion/fusion asmjit/asmjit yaml-cpp/yaml-cpp SoundTouch/soundtouch stblib/stb \
          feralinteractive/feralinteractive wolfssl/wolfssl
      '';
    };

    patches = gt6Patches;
  });

  # Official RPCS3 patch database (API wraps the YAML). Content moves; the
  # update script refreshes outputHash together with the launcher pin.
  rpcs3OfficialPatches = stdenvNoCC.mkDerivation {
    name = "rpcs3-patch.yml";
    nativeBuildInputs = [
      curl
      jq
      cacert
    ];
    outputHashMode = "flat";
    outputHashAlgo = "sha256";
    outputHash = "sha256-viD4KG3T7L9dW5cvum4efOY8s20F4aAwai6r9LNAS/o=";
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
    buildCommand = ''
      curl -fsSL -A 'GT6-Launcher' \
        'https://rpcs3.net/compatibility?patch&api=v1&v=1.2' \
        | jq -r .patch > "$out"
    '';
  };

  importedPatches = fetchurl {
    name = "imported_patch.yml";
    url = "https://raw.githubusercontent.com/AlexHaust/granturismo-RPCS3-patches/main/imported_patch.yml";
    hash = "sha256-9mCLQK6UZsAqSOLr5J+nFNAzs28Qwwx7Aa3mhKlpQak=";
  };

  # EU (BCES01893) 1.02→1.22 update chain (~10.5 GiB). Same architecture for
  # every x86_64-linux build; installing them into the seed is done below when
  # gameFiles is set.
  bces01893Updates = import ./bces01893-updates.nix { inherit fetchurl; };

  python = python3.withPackages (ps: [
    ps.pyside6
    ps.pyyaml
  ]);

  sdlLibPath = lib.makeLibraryPath [
    SDL2
    sdl3
    vulkan-loader
  ];
in
stdenv.mkDerivation {
  pname = "gran-turismo-6-pc";
  inherit version src;

  patches = [
    ./bundle-firmware.patch
    ./bundle-updates.patch
    ./shortcut-wrapper.patch
    ./nix-precompile.patch
    ./default-performance-settings.patch
  ];

  nativeBuildInputs = [
    copyDesktopItems
    makeWrapper
  ];

  buildInputs = [
    python
    SDL2
    sdl3
    vulkan-loader
  ];

  dontBuild = true;

  desktopItems = [
    (makeDesktopItem {
      name = "gt6-launcher";
      desktopName = "GT6 Launcher";
      genericName = "Gran Turismo 6 Launcher";
      comment = "Gran Turismo 6 on RPCS3 - setup, updates, patches, mods and LAN";
      exec = "gt6-launcher";
      icon = "gt6-launcher";
      categories = [
        "Game"
        "Emulator"
      ];
    })
  ];

  installPhase = ''
    runHook preInstall

    app=$out/share/gran-turismo-6-pc
    mkdir -p "$app"
    cp -a gt6launcher "$app/"
    install -Dm644 LICENSE "$app/LICENSE"
    install -Dm644 README.md "$app/README.md"
    install -Dm644 ${ps3Firmware} \
      "$app/gt6launcher/data/firmware/PS3UPDAT.PUP"

    mkdir -p "$app/gt6launcher/data/patches"
    install -Dm644 ${rpcs3OfficialPatches} "$app/gt6launcher/data/patches/patch.yml"
    install -Dm644 ${importedPatches} "$app/gt6launcher/data/patches/imported_patch.yml"

    mkdir -p "$app/gt6launcher/data/updates/BCES01893"
    ${lib.concatMapStrings (pkg: ''
      ln -s ${pkg} "$app/gt6launcher/data/updates/BCES01893/${pkg.name}"
    '') bces01893Updates}

    install -Dm644 gt6launcher/data/img/icon.png \
      "$out/share/icons/hicolor/256x256/apps/gt6-launcher.png"

    runHook postInstall
  '';

  postFixup = ''
    mkdir -p "$out/bin" "$out/libexec"
    makeWrapper ${python}/bin/python3 "$out/libexec/gt6-launcher" \
      --add-flags "-m gt6launcher" \
      --prefix PYTHONPATH : "$out/share/gran-turismo-6-pc" \
      --prefix LD_LIBRARY_PATH : "${sdlLibPath}" \
      --prefix PATH : "${lib.makeBinPath [ xdg-user-dirs ]}" \
      --set GT6L_RPCS3 "$out/bin/rpcs3-gt6" \
      ${
        lib.optionalString (gameFiles != null) ''
          --set GT6L_PREPARED_GAME ${lib.escapeShellArg (toString gameFiles)} \
        ''
      }--set-default SSL_CERT_FILE "${cacert}/etc/ssl/certs/ca-bundle.crt"

    substitute ${./launcher.sh} "$out/bin/gt6-launcher" \
      --replace-fail @shell@ "${stdenv.shell}" \
      --replace-fail @bwrap@ "${bubblewrap}/bin/bwrap" \
      --replace-fail @flock@ "${util-linux}/bin/flock" \
      --replace-fail @realpath@ "${lib.getExe' coreutils "realpath"}" \
      --replace-fail @hasGame@ "${if gameFiles != null then "yes" else "no"}" \
      --replace-fail @out@ "$out"
    chmod +x "$out/bin/gt6-launcher"

    # find_rpcs3 treats a binary whose name contains "gt6" as the patched build.
    makeWrapper ${rpcs3Gt6}/bin/rpcs3 $out/bin/rpcs3-gt6

    # Portable same-arch preparation: install firmware (and the EU update chain
    # when gameFiles is available) into the store-backed data tree used at
    # launch. PPU/SPU LLVM caches are precompiled below when gameFiles is set.
    seed=$out/share/gran-turismo-6-pc/seed
    export GT6L_HOME="$seed"
    export GT6L_RPCS3="$out/bin/rpcs3-gt6"
    export QT_QPA_PLATFORM=offscreen
    export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
    mkdir -p "$seed"
    echo "=== seed: install PS3 firmware ${ps3FirmwareVersion} ==="
    "$out/libexec/gt6-launcher" firmware \
      "$out/share/gran-turismo-6-pc/gt6launcher/data/firmware/PS3UPDAT.PUP"
    ${lib.optionalString (gameFiles != null) ''
      echo "=== seed: register game dump and install BCES01893 → 01.22 ==="
      # Stage bundled PKGs into the launcher download cache so install_chain
      # never needs the network (the Nix sandbox has none).
      mkdir -p "$seed/downloads/BCES01893"
      cp -a "$out/share/gran-turismo-6-pc/gt6launcher/data/updates/BCES01893/." \
        "$seed/downloads/BCES01893/"
      "$out/libexec/gt6-launcher" add-game ${lib.escapeShellArg (toString gameFiles)}
      "$out/libexec/gt6-launcher" updates BCES01893 --target 01.22
      # Stage patch DBs into the launcher data dir so prepare() does not fetch.
      mkdir -p "$seed/patches"
      cp -a "$out/share/gran-turismo-6-pc/gt6launcher/data/patches/." "$seed/patches/"
      "$out/libexec/gt6-launcher" prepare BCES01893
      # Disc path for RPCS3 (PS3_GAME marker). Needed when booting the update EBOOT.
      printf 'BCES01893: %s/./\n' ${lib.escapeShellArg (toString gameFiles + "/PS3_GAME")} \
        > "$seed/config/rpcs3/games.yml"
      # Pin LLVM target (directory-boot reads the global config; play uses custom).
      for yml in "$seed/config/rpcs3/config.yml" \
                 "$seed/config/rpcs3/custom_configs/config_BCES01893.yml"; do
        sed -i 's/Use LLVM CPU:.*/Use LLVM CPU: "x86-64-v3"/' "$yml"
        grep -q 'Use LLVM CPU: "x86-64-v3"' "$yml"
        echo "pinned Use LLVM CPU in $yml"
      done

      # Directory boot compiles LLVM caches then stops. --headless forces Null
      # video/audio (no host GPU). Caches are x86-64-v3 so any v3+ host can
      # reuse them (not the builder's native znver*/skylake). Keep --headless
      # last: RPCS3 misparses it as the first option.
      echo "=== seed: LLVM PPU/SPU precompile (x86-64-v3, headless Null renderer) ==="
      ulimit -l unlimited 2>/dev/null || true
      # Point RPCS3 at the seed the same way the launcher does (not $HOME).
      export XDG_CONFIG_HOME="$seed/config"
      export XDG_CACHE_HOME="$seed/cache"
      export GT6_LAUNCHER_TOOL=1
      # Keep Pulse/Cubeb runtime state out of the seed (avoids /build dangling symlinks).
      export XDG_RUNTIME_DIR="$TMPDIR/gt6-runtime"
      mkdir -p "$XDG_RUNTIME_DIR"
      chmod 700 "$XDG_RUNTIME_DIR"
      export PULSE_RUNTIME_PATH="$XDG_RUNTIME_DIR/pulse"
      "$out/bin/rpcs3-gt6" --no-gui ${lib.escapeShellArg (toString gameFiles)} --headless \
        >"$seed/precompile.stdout" 2>&1 &
      prePid=$!
      ready=0
      for i in $(seq 1 120); do
        sleep 10
        if ! kill -0 "$prePid" 2>/dev/null; then
          wait "$prePid" || true
          ready=1
          break
        fi
        # Require a real SPU wave (not the early "Workers built 0 programs").
        if [ -d "$seed/cache/rpcs3/cache/BCES01893" ] \
          && grep -E -q 'SPU Runtime: Workers built [1-9][0-9]{3,} programs' \
               "$seed/cache/rpcs3/RPCS3.log" 2>/dev/null; then
          sleep 30
          kill "$prePid" 2>/dev/null || true
          sleep 5
          kill -9 "$prePid" 2>/dev/null || true
          wait "$prePid" 2>/dev/null || true
          ready=1
          break
        fi
        echo "  precompile still running ($((i * 10))s)..."
      done
      unset XDG_CONFIG_HOME XDG_CACHE_HOME GT6_LAUNCHER_TOOL XDG_RUNTIME_DIR PULSE_RUNTIME_PATH
      if [ "$ready" != 1 ] || [ ! -d "$seed/cache/rpcs3/cache/BCES01893" ]; then
        echo "LLVM precompile failed; last log:" >&2
        tail -80 "$seed/cache/rpcs3/RPCS3.log" >&2 || true
        tail -40 "$seed/precompile.stdout" >&2 || true
        exit 1
      fi
      # Mark the compile fingerprint so the launcher skips first-start notices.
      ${python}/bin/python3 - <<'PY'
      import json
      import os
      from pathlib import Path

      path = Path(os.environ["GT6L_HOME"]) / "launcher.json"
      data = json.loads(path.read_text())
      tid, ver, rp = "BCES01893", "01.22", "rpcs3-gt6"
      spu = data.get("profile", {}).get("spu_block_size", "Mega")
      fingerprint = f"{tid}|{ver}|{rp}|{spu}"
      compiled = data.setdefault("compiled", [])
      if fingerprint not in compiled:
          compiled.append(fingerprint)
      data.setdefault("installed_once", {})[f"{tid}|{ver}"] = True
      path.write_text(json.dumps(data, indent=1) + "\n")
      print("marked compiled:", fingerprint)
      PY
      # Drop bulky logs and any accidental Pulse client state from the seed.
      rm -f "$seed/precompile.stdout"
      rm -rf "$seed/config/pulse"
      rm -f "$seed/cache/rpcs3/RPCS3.log" "$seed/cache/rpcs3/RPCS3.log.gz" \
        "$seed/cache/rpcs3/RPCS3.buf" "$seed/cache/rpcs3/TTY.log"
      find "$seed/cache/rpcs3" -type d -name shaderlog -exec rm -rf {} + 2>/dev/null || true
      echo "=== seed: LLVM cache size ==="
      du -sh "$seed/cache/rpcs3/cache"
      # Avoid find|grep -q (pipefail + SIGPIPE looks like failure when matches exist).
      if [ -z "$(find "$seed/cache/rpcs3/cache" -name '*x86-64-v3*' -print -quit)" ]; then
        echo "expected x86-64-v3 LLVM objects in the seed cache" >&2
        find "$seed/cache/rpcs3/cache" -name '*.obj.gz' | head -5 >&2 || true
        exit 1
      fi
      if [ -n "$(find "$seed/cache/rpcs3/cache" -name '*znver*' -print -quit)" ]; then
        echo "seed cache still contains host-CPU (znver*) objects" >&2
        exit 1
      fi
    ''}
    # Drop download copies under the seed; the package already ships the PKGs.
    rm -rf "$seed/downloads"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    export HOME="$TMPDIR/gt6-home"
    export GT6L_HOME="$out/share/gran-turismo-6-pc/seed"
    export XDG_DATA_HOME="$HOME/.local/share"
    export XDG_CONFIG_HOME="$HOME/.config"
    export PATH="$out/bin:$PATH"
    PYTHONPATH="$out/share/gran-turismo-6-pc" ${python}/bin/python3 - <<'PY'
    import os
    import shlex
    import subprocess
    from pathlib import Path

    from gt6launcher import shortcut

    entry = Path(shortcut.create()).read_text()
    command = next(line.removeprefix("Exec=") for line in entry.splitlines() if line.startswith("Exec="))
    args = shlex.split(command)
    assert args == ["gt6-launcher", "play"], args
    env = os.environ.copy()
    del env["PYTHONPATH"]
    subprocess.run([os.environ["out"] + "/libexec/" + args[0], *args[1:], "--help"],
                   cwd=Path.home(), env=env, check=True)
    PY
    test -d "$out/share/gran-turismo-6-pc/seed/config/rpcs3/dev_flash/vsh/module"
    test -f "$out/share/gran-turismo-6-pc/gt6launcher/data/patches/patch.yml"
    test -f "$out/share/gran-turismo-6-pc/gt6launcher/data/patches/imported_patch.yml"
    test -e "$out/share/gran-turismo-6-pc/gt6launcher/data/updates/BCES01893/EP9001-BCES01893_00-0000000000000000-A0122-V0100-PE.pkg"
    ${lib.optionalString (gameFiles != null) ''
      if "$out/bin/gt6-launcher" updates; then
        echo "the prepared package accepted a runtime update command" >&2
        exit 1
      fi
      test -d "$out/share/gran-turismo-6-pc/seed/config/rpcs3/dev_hdd0/game/BCES01893"
      test -d "$out/share/gran-turismo-6-pc/seed/cache/rpcs3/cache/BCES01893"
      test -n "$(find "$out/share/gran-turismo-6-pc/seed/cache/rpcs3/cache" -name '*x86-64-v3*' -print -quit)"
      ${python}/bin/python3 -c "import json; d=json.load(open('$out/share/gran-turismo-6-pc/seed/launcher.json')); assert 'BCES01893|01.22|rpcs3-gt6|Mega' in d['compiled'], d['compiled']"
      ${python}/bin/python3 - <<'PY'
      import os
      import yaml
      cfg = yaml.safe_load(open(os.environ["out"] + "/share/gran-turismo-6-pc/seed/config/rpcs3/custom_configs/config_BCES01893.yml"))
      vid = cfg["Video"]
      assert vid["Force CPU Blit"] is True, vid
      assert vid["Write Color Buffers"] is False, vid
      assert vid["Read Color Buffers"] is False, vid
      assert vid["Resolution Scale"] == 100, vid
      assert vid["Output Scaling Mode"] == "FidelityFX Super Resolution", vid
      assert vid["Vulkan"]["Asynchronous Texture Streaming"] is True, vid["Vulkan"]
      assert vid["Vulkan"]["Use Re-BAR for GPU uploads"] is True, vid["Vulkan"]
      PY
      QT_QPA_PLATFORM=offscreen GT6L_RPCS3="$out/bin/rpcs3-gt6" \
        GT6L_PREPARED_GAME=${lib.escapeShellArg (toString gameFiles)} \
        FONTCONFIG_FILE="${makeFontsConf { fontDirectories = [ dejavu_fonts ]; }}" \
        PYTHONPATH="$out/share/gran-turismo-6-pc" ${python}/bin/python3 -X faulthandler - <<'PY'
      import os

      from PySide6.QtCore import QTimer
      from PySide6.QtWidgets import QApplication
      from gt6launcher import ui

      class CheckedWindow(ui.MainWindow):
          def __init__(self):
              super().__init__()
              for attr in ("fw_btn", "fw_lbl", "game_box", "games_lbl", "upd_btn", "upd_lbl", "target_box",
                           "parallel_spin", "delete_pkgs", "auto_opt_btn", "restore_opt_btn"):
                  assert not hasattr(self, attr), f"unexpected prep UI widget: {attr}"
              assert "spu_block_size" not in self.ctl, self.ctl.keys()
              assert self.s.spu_block_size == "Mega", self.s.spu_block_size
              assert self.s.render_path == "cpu_blit", self.s.render_path
              assert self.current().image.path == os.environ["GT6L_PREPARED_GAME"]
              assert self.play_btn.isEnabled()
              QTimer.singleShot(0, QApplication.instance().quit)

          def _load_patch_index(self):
              # The patch index is unrelated to launch readiness and uses a worker thread.
              self._patch_index = []
              self._fill_patch_list()

      ui.MainWindow = CheckedWindow
      assert ui.main() == 0
      PY
    ''}

    runHook postInstallCheck
  '';

  passthru = {
    inherit rpcs3Gt6 bces01893Updates;
    updateScript = writeShellApplication {
      name = "update-gran-turismo-6-pc";
      runtimeInputs = [
        git
        nix
        nixfmt
        python3
      ];
      text = ''
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        export UPDATE_NIX_ATTR_PATH="gran-turismo-6-pc"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description = "Gran Turismo 6 launcher with a GT6-patched RPCS3 build";
    longDescription = ''
      A PySide6 launcher and a GT6-tuned RPCS3 built from source. The Nix build
      installs Sony PS3 firmware ${ps3FirmwareVersion}, bundles the official and
      AlexHaust patch databases, and ships the EU (BCES01893) 1.02→1.22 update
      packages. When gameFiles is set (gt6bces01893 by default) it also installs
      that update chain into a seed RPCS3 data tree for x86_64-linux and
      headlessly precompiles PPU/SPU LLVM caches for x86-64-v3 (Null renderer,
      no GPU). GPU shader caches still build at runtime.
      The launcher reads the prepared tree through a rootless overlay. Linux
      user namespaces and writable overlayfs support are required. Recompilation
      controls are hidden and Play uses the configured gameFiles input.
    '';
    homepage = "https://github.com/Mabec-games/Gran-Turismo-6-PC";
    changelog = "https://github.com/Mabec-games/Gran-Turismo-6-PC/releases/tag/v${version}";
    license = with lib.licenses; [
      gpl3Plus
      unfreeRedistributableFirmware
    ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryFirmware
    ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "gt6-launcher";
  };
}
