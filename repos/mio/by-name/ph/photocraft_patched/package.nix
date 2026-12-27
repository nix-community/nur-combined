{
  lib,
  photocraft,
}:

# The nixpkgs test creates a path containing 0xff. Filesystems that enforce
# UTF-8 names (APFS, ZFS with utf8only=on) return EILSEQ, so the test fails.
# The suffix recognition it checks does not need a real non-UTF-8 path here.
photocraft.overrideAttrs (old: {
  pname = "photocraft_patched";
  checkFlags =
    (old.checkFlags or [ ])
    ++ lib.filter (f: !(lib.elem f (old.checkFlags or [ ]))) [
      "--skip=batch::tests::batch_inputs_recognize_gimp_xcf_names_but_not_arbitrary_gzip"
    ];
})
