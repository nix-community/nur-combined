{
  ladybird,
}:

ladybird.overrideAttrs (old: {
  pname = "ladybird_patched";

  patches = (old.patches or [ ]) ++ [
    # Built-in "YT Mirror" user script (ported from the Chrome extension) injected
    # into YouTube documents by the WebContent process. See the patch for details.
    ./0001-yt-mirror-builtin-user-script.patch
  ];

  postPatch = (old.postPatch or "") + ''
    # Cargo 1.100 changed the layout of build-script output from
    # build/<crate>-<hash>/root-output to build/<crate>/<hash>/run/root-output.
    # Teach the FFI header sync script to find both layouts.
    substituteInPlace Meta/CMake/sync_rust_ffi_header.cmake \
      --replace-fail \
      'file(GLOB root_output_files "''${CARGO_BUILD_SCRIPT_DIR}/''${CRATE_NAME}-*/root-output")' \
      'file(GLOB root_output_files "''${CARGO_BUILD_SCRIPT_DIR}/''${CRATE_NAME}-*/root-output" "''${CARGO_BUILD_SCRIPT_DIR}/''${CRATE_NAME}/*/run/root-output")'
  '';
})
