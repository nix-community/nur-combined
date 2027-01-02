{
  lib,
  callPackage,
  targetPackages,
  wrapBintoolsWith,
  bald,
  bald-unwrapped,
  nixpkgs,
}:
let
  ldWrapper = nixpkgs.path + "/pkgs/build-support/bintools-wrapper/ld-wrapper.sh";
  targetPrefix = targetPackages.stdenv.cc.bintools.targetPrefix;
  useBaldLinker = callPackage ./use-bald-linker.nix { inherit bald; };
in
(wrapBintoolsWith {
  bintools = bald-unwrapped;
  # gcc's -fuse-ld only accepts a fixed set of linker names, so also
  # provide `ld` for selecting bald with -B<dir>, as upstream recommends.
  extraBuildCommands = ''
    wrap bald ${ldWrapper} ${lib.getExe bald-unwrapped}
    wrap ${targetPrefix}ld.bald ${ldWrapper} ${lib.getExe bald-unwrapped}
    # libtool builds no shared libraries unless `ld --help` lists ELF among
    # the supported targets, which bald only does when run as a GNU-style
    # linker name. Not in a bin directory, whose parent bald would take for
    # the name of a cross target.
    mkdir -p $out/libexec/bald
    ln -s ${lib.getExe bald-unwrapped} $out/libexec/bald/ld
    wrap ${targetPrefix}ld ${ldWrapper} $out/libexec/bald/ld
  ''
  + lib.optionalString (targetPrefix != "") ''
    ln -s ${targetPrefix}ld.bald $out/bin/ld.bald
  '';
}).overrideAttrs
  (prevAttrs: {
    passthru = (prevAttrs.passthru or { }) // {
      inherit useBaldLinker;
      # Updated with bald-unwrapped
      updateScript = null;
      tests = callPackage ./tests.nix { inherit bald useBaldLinker; };
    };
  })
