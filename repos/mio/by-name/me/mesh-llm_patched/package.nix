{
  lib,
  mesh-llm,
}:

let
  # Tests that create non-UTF-8 filenames (0xff) directly on the filesystem.
  # Upstream already skips them on macOS because APFS rejects non-UTF-8 names,
  # but ZFS on Linux with utf8only=on rejects them with EILSEQ (errno 84) too.
  zfsCheckSkips = [
    "--skip=skills::tests::a_skill_directory_name_that_is_not_utf8_is_reported_escaped"
    "--skip=source::content_addressed::tests::identity_rejects_non_utf8_canonical_parent"
  ];
in
mesh-llm.overrideAttrs (old: {
  pname = "mesh-llm_patched";
  # Reuse nixpkgs' FOD so changing pname does not force a pnpmDeps cache miss.
  pnpmDeps = mesh-llm.pnpmDeps;

  checkFlags =
    (old.checkFlags or [ ]) ++ lib.filter (f: !(lib.elem f (old.checkFlags or [ ]))) zfsCheckSkips;

  passthru = builtins.removeAttrs (old.passthru or { }) [ "updateScript" ];
})
