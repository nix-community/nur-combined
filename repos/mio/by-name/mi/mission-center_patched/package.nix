{ mission-center }:

mission-center.overrideAttrs (old: {
  pname = "mission-center_patched";
  patches = (old.patches or [ ]) ++ [ ./lpcamm2-form-factor.patch ];

  # Newer Cargo (seen with 1.100.1) uses the new build-dir layout, where OUT_DIR is
  # `debug/build/<pkg>/<hash>/out`. magpie's platform-linux build.rs resolves
  # its 3rdparty dir as `$OUT_DIR/../../native`, which is now
  # `debug/build/magpie-platform-linux/native` instead of the
  # `debug/build/native` that nixpkgs pre-populates with nvtop. Point the new
  # location at the pre-populated one so build.rs does not try to download.
  postPatch = old.postPatch + ''
    mkdir -p "$SRC_DIR/build/subprojects/magpie/src/debug/build/magpie-platform-linux"
    ln -s ../native "$SRC_DIR/build/subprojects/magpie/src/debug/build/magpie-platform-linux/native"
  '';
})
