{
  lib,
  pkgs,
  bald,
}:
# A stdenv adapter that makes the cc wrapper use bald as the linker.
#
# Clang has no built-in knowledge of bald, but supports an arbitrary linker
# path via --ld-path.  GCC has no path-valued -fuse-ld, so point -B at a
# directory whose `ld` is bald instead.
stdenv:
let
  # Mirrors the fallback in nixpkgs' stdenv/adapters.nix; a stdenv passed to
  # `override` does not necessarily carry its own mkDerivationFromStdenv.
  defaultMkDerivationFromStdenv =
    let
      makeDerivationFile = import (pkgs.path + /pkgs/stdenv/generic/make-derivation.nix) lib pkgs.config;
    in
    stdenv: (makeDerivationFile stdenv).mkDerivation;

  # The bald wrapper exposes `ld.bfd`, the documented GNU-ld-mode entry
  # point.  Unlike the default ELF LLD flavor, GNU mode honours the driver's
  # `-plugin` for LLVMgold/liblto_plugin LTO links.
  flags =
    if stdenv.cc.isClang then
      if stdenv.targetPlatform.isWasm then
        "-fuse-ld=${lib.getExe bald}"
      else
        "--ld-path=${lib.getExe' bald "ld.bfd"}"
    else if stdenv.cc.isGNU then
      "-B${lib.getBin bald}/bin -fuse-ld=bfd"
    else
      throw "useBaldLinker: unsupported compiler ${stdenv.cc.name}";
in
stdenv.override (old: {
  mkDerivationFromStdenv =
    stdenvSelf:
    let
      mkDerivation = (old.mkDerivationFromStdenv or defaultMkDerivationFromStdenv) stdenvSelf;
    in
    args:
    (mkDerivation args).overrideAttrs (prev: {
      env = (prev.env or { }) // {
        NIX_CFLAGS_LINK = toString (prev.env.NIX_CFLAGS_LINK or "") + " ${flags}";
      };
    });
})
