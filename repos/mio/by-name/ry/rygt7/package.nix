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
          cp -a "$prx" "$game/libs/"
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

      ${lib.optionalString (!isDarwin) ''
        # GT7 1.71 imports NIDs the Linux runtime does not export (the shadGT
        # renderer and a few guest libraries), and the loader stops at the first
        # one with "undefined symbol: <NID>". Stub every NID that no loaded
        # runtime library provides, so the game starts; each stub reports itself
        # on its first call.
        python3 ${./missing-nid-stubs.py} "$game/GT7" "$game/libs" "$game/libs/missing-nids.c"
        "$CC" -shared -fPIC -Wl,-soname,libMissingNids.prx \
          -o "$game/libs/libMissingNids.prx" "$game/libs/missing-nids.c"
        rm -f "$game/libs/missing-nids.c"
      ''}

      # ryty writes the ported image without the executable bit, and the guest
      # runtime resolves /app0 against its working directory.
      chmod 755 "$game/GT7"
      cat > "$out/bin/GT7" <<EOF
    #!${stdenv.shell}
    cd "$game" || exit 1
    ${lib.optionalString (!isDarwin) ''export LD_PRELOAD="$game/libs/libMissingNids.prx"''}
    exec ./GT7 "\$@"
    EOF
      chmod 755 "$out/bin/GT7"
  '';

  # The prepared game is too large to check again here; the stub generator and
  # the preload that makes the ported image start are checked on a fixture.
  installCheckPhase = (old.installCheckPhase or "") + ''
    python3 ${./test-missing-nid-stubs.py}
  '';

  passthru = (old.passthru or { }) // {
    inherit gt7ps4;
  };
})
