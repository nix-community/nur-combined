{
  lib,
  stdenv,
  rygt,
  requireFileT,
  orbis,
}:

let
  gt7ps4 = requireFileT {
    id = "6337488C33E7684E0A81D6F5DAB799FD6D69AF3F";
    hash = "sha256-be7Ne56jvteEcWfLw7dZ7DFA3fzhR2h9gWN9thFs+OY=";
  };
  isDarwin = stdenv.hostPlatform.isDarwin;
  # `ryty` emits an executable in the format of the host it runs on, so the
  # prepared game is a Mach-O image on Darwin and an ELF image on Linux.
  portTarget = if isDarwin then "macos" else "linux";

  basePkg = "${gt7ps4}/CUSA24769_GRANTURISMO7_v1.71.pkg";
  fixPkg = "${gt7ps4}/CUSA24769_GRANTURISMO7_v1.71_Fix_9.00.pkg";
in
rygt.overrideAttrs (old: {
  pname = "rygt7";
  patches = (old.patches or [ ]) ++ [ ./gt7-ps4-default.patch ];

  meta = old.meta // {
    description = "RyGT executable porter configured for Gran Turismo 7 on PS4";
    mainProgram = "GT7";
    platforms = [
      "aarch64-darwin"
      "x86_64-darwin"
      "x86_64-linux"
    ];
  };

  # The prepared game is produced by the build itself, so the package installs
  # the same layout `ryty` expects at runtime: GT7, libs/ and app0/CUSA24769.
  postInstall = (old.postInstall or "") + ''
      game="$out/share/rygt7/game"
      title="$game/app0/CUSA24769"
      mkdir -p "$game/app0"

      # gt7ps4 holds the 9.00-fixable CUSA24769 v1.71 PKG set; the package files
      # are only a build input, the extracted game is what gets installed.
      #
      # orbis exits 3 when it skips an entry: sce_sys/license.info is encrypted
      # with a per-console key that is not in the package, and it is DRM metadata
      # the guest runtime never reads. Every other entry is extracted.
      status=0
      ${lib.getExe orbis} extract ${basePkg} -o "$title" || status=$?
      if [ "$status" -ne 0 ] && [ "$status" -ne 3 ]; then
        echo "orbis extract failed for ${basePkg} (exit $status)" >&2
        exit 1
      fi

      # The Fix_9.00 package is a cumulative 1.71 update (new eboot.bin, modules
      # and sce_sys metadata); merging it yields the tree the console runs.
      ${lib.getExe orbis} install ${fixPkg} --base "$title" --merge

      for required in eboot.bin sce_module/libc.prx sce_sys/param.sfo contents/gt.idx; do
        if [ ! -s "$title/$required" ]; then
          echo "extracted game is missing $required" >&2
          exit 1
        fi
      done

      mkdir -p "$game/libs"
      # The Darwin build only provides the GT7 supplemental module (and only on
      # x86-64), because the base Ryty guest libraries are x86-64 Linux builds.
      for prx in "$out"/lib/rygt/*.prx; do
        if [ -e "$prx" ]; then
          # Share the installed runtime so its post-fixup changes also reach GT7.
          name="$(basename "$prx")"
          ln -s "../../../../lib/rygt/$name" "$game/libs/$name"
        fi
      done
      ${lib.optionalString (!isDarwin) ''
        if [ -z "$(ls -A "$game/libs")" ]; then
          echo "rygt installed no runtime libraries" >&2
          exit 1
        fi
      ''}

      # libSceSecure and logiWheel ship next to the executable instead of in
      # sce_module, but `ryty` converts guest modules from sce_module only.
      for module in libSceSecure.prx logiWheel.prx; do
        if [ -f "$title/$module" ]; then
          cp -f "$title/$module" "$title/sce_module/$module"
        fi
      done

      (
        cd "$game"
        "$out/bin/ryty" --target ${portTarget} --ps4 \
          --app0 app0/CUSA24769 --skip-syscall-check --verify \
          app0/CUSA24769/eboot.bin ./GT7
      )

      # ryty writes the ported image without the executable bit, and the guest
      # runtime resolves /app0 against its working directory.
      chmod 755 "$game/GT7"
      cat > "$out/bin/GT7" <<EOF
    #!${stdenv.shell}
    # Readonly dump stays in the store (RYGT_APP0). Writable state is under
    # XDG — never symlink or copy the store tree into HOME for discovery.
    data="\''${XDG_DATA_HOME:-\$HOME/.local/share}/rygt7"
    mkdir -p "\$data/logs/CUSA24769"
    # GameSerial on Linux used to always pick GT Sport unless this is set; keep
    # it even after /proc/self/exe detection so a renamed binary still runs as GT7.
    export SHADGT_GAME=gt7
    export RYGT_APP0="$game/app0/CUSA24769"
    export RYGT_LOG_DIRECTORY="\$data/logs/CUSA24769"
    cd "\$data" || exit 1
    exec "$game/GT7" "\$@"
    EOF
      chmod 755 "$out/bin/GT7"

      # Porting already ran in this build: drop the recomp/port UI so users cannot
      # pick another result. Keep `ryty` for install checks / advanced use.
      rm -f "$out/bin/ryty-gui"
      ${lib.optionalString isDarwin ''
        rm -rf "$out/Applications/ryty-gui.app"
      ''}

      ${lib.optionalString (!isDarwin) ''
        # Smoke with a throwaway writable root; /app0 must resolve via RYGT_APP0
        # to the store dump (not a HOME copy). Stderr is freopen'd into the log.
        smoke="$TMPDIR/rygt7-smoke"
        mkdir -p "$smoke"
        set +e
        timeout 120 env XDG_DATA_HOME="$smoke" HOME="$smoke" \
          LD_DEBUG=bindings LD_DEBUG_OUTPUT="$smoke/bindings" "$out/bin/GT7" >/dev/null 2>/dev/null
        status=$?
        set -e
        log="$smoke/rygt7/logs/CUSA24769/stderr.log"
        if ! grep -q 'app0/CUSA24769' "$log"; then
          echo "GT7 smoke check did not report app0/CUSA24769 (exit $status):" >&2
          cat "$log" >&2 || true
          exit 1
        fi
        if ! grep -Eq 'libSceVideoOut\.prx .* to .*libSDL3\.so.*symbol .SDL_Init. ' "$smoke"/bindings.*; then
          echo "GT7 did not bind the renderer's SDL_Init to SDL3 (exit $status):" >&2
          cat "$log" >&2
          exit 1
        fi
      ''}
  '';

  preInstallCheck =
    (old.preInstallCheck or "")
    + lib.optionalString (!isDarwin) ''
      for prx in "$out"/share/rygt7/game/libs/*.prx; do
        test -e "$prx"
      done
      grep -q 'SHADGT_GAME=gt7' "$out/bin/GT7"
      grep -q 'RYGT_APP0=' "$out/bin/GT7"
      test ! -e "$out/bin/ryty-gui"
    '';

  passthru = (old.passthru or { }) // {
    inherit gt7ps4;
  };
})
