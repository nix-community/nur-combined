# Vendored copy of nix/wine.nix from getlinda/linda at
# ca81ee54b4737e2980b9e3a72fbac009a71bd1a2 (see ../package.nix for why this is vendored).
# Local changes are marked with comments where they occur.
# Cross-compiled 32-bit and 64-bit Windows PE binaries for Linda's Wine/Proton bridge and
# NVDA Controller Client support. Built in a no-CC derivation so MinGW's setup-hook never clobbers
# the native C/C++ compiler in nix/linda.nix.
{
  lib,
  # The pinned upstream source tree, handed in by the wrapper in
  # ../package.nix (local change; see src below).
  lindaSrc,
  stdenvNoCC,
  gnumake,
  mingw64Cc,
  mingw32Cc,
  wine,
  mingw64McfgLib,
  mingw32McfgLib,
  mingw64McfgInc,
  mingw32McfgInc,
}:
stdenvNoCC.mkDerivation {
  pname = "linda-wine";
  version = "0.1";

  # Upstream's expression narrows the source to its own wine/
  # directory with lib.fileset over its checkout. Local change: the
  # vendored expression takes the whole pinned tree (lindaSrc),
  # because a fileset over the fetched tree reads it during
  # evaluation, which restricted evaluation forbids. The build runs
  # make -C wine from the tree root either way; only the rebuild
  # granularity coarsens.
  src = lindaSrc;

  nativeBuildInputs = [
    gnumake
    mingw64Cc
    mingw32Cc
    wine
  ];

  LINDA_MINGW64_MCFGTHREAD_LIB = mingw64McfgLib;
  LINDA_MINGW32_MCFGTHREAD_LIB = mingw32McfgLib;
  LINDA_MINGW64_MCFGTHREAD_INC = mingw64McfgInc;
  LINDA_MINGW32_MCFGTHREAD_INC = mingw32McfgInc;

  buildPhase = ''
    runHook preBuild
    make -C wine -j$NIX_BUILD_CORES BUILD_DIR="$PWD/build/wine" all
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    make -C wine BUILD_DIR="$PWD/build/wine" PREFIX="$out" install
    runHook postInstall
  '';

  meta = {
    description = "Linda's Wine bridge and NVDA Controller Client PE binaries";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.linux;
  };
}
