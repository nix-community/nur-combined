{
  lib,
  disktree,
}:

let
  # Tests that fail on ZFS when utf8only=on and/or st_blocks lags the ZIL.
  # Same disk_usage skip as https://github.com/NixOS/nixpkgs/pull/599553;
  # the non-unicode ones create filenames with 0xff, which ZFS rejects.
  zfsCheckSkips = [
    # Asserts allocated size right after write; on ZFS st_blocks lags until
    # the txg commits (fsync only hits the ZIL). Upstream tobi/disktree#109
    # does not fix that.
    "--skip=scan::tests::disk_usage_is_whole_allocation_units"
    # Creates a path containing 0xff; ZFS with utf8only=on returns EILSEQ.
    "--skip=argument_tests::worker_options_preserve_a_non_unicode_root"
    "--skip=removal::tests::scanned_lossy_name_cannot_remove_literal_replacement_sibling"
    "--skip=removal::tests::scanned_lossy_directory_cannot_remove_literal_replacement_child"
  ];
in
disktree.overrideAttrs (old: {
  pname = "disktree_patched";
  checkFlags =
    (old.checkFlags or [ ]) ++ lib.filter (f: !(lib.elem f (old.checkFlags or [ ]))) zfsCheckSkips;
})
