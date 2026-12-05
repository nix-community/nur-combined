{
  lib,
  buildPackages,
  stdenv,
  wrapBintoolsWith,
  path,
  bald-unwrapped,
}:
let
  ldWrapper = path + /pkgs/build-support/bintools-wrapper/ld-wrapper.sh;
in
wrapBintoolsWith {
  bintools = bald-unwrapped;
  extraBuildCommands = ''
    wrap bald ${ldWrapper} ${lib.getExe buildPackages.bald-unwrapped}
    wrap ld.bald ${ldWrapper} ${lib.getExe buildPackages.bald-unwrapped}
    wrap ld.bfd ${ldWrapper} ${lib.getExe' buildPackages.bald-unwrapped "ld.bfd"}
    wrap ${stdenv.cc.bintools.targetPrefix}ld ${ldWrapper} ${lib.getExe buildPackages.bald-unwrapped}
    wrap ${stdenv.cc.bintools.targetPrefix}ld.bald ${ldWrapper} ${lib.getExe buildPackages.bald-unwrapped}
    wrap ${stdenv.cc.bintools.targetPrefix}ld.bfd ${ldWrapper} ${lib.getExe' buildPackages.bald-unwrapped "ld.bfd"}
  '';
}
