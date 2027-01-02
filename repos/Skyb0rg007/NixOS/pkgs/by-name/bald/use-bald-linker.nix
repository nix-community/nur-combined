# A stdenv adapter like nixpkgs' useMoldLinker:
# `hello.override { stdenv = useBaldLinker stdenv; }` links hello with bald.
{
  lib,
  stdenvAdapters,
  bald,
}:
stdenv:
if !stdenv.targetPlatform.isLinux then
  throw "useBaldLinker currently only supports Linux (ELF) targets"
else
  let
    stdenv' = stdenv.override (prev: {
      allowedRequisites = null;
      # gcc's -fuse-ld doesn't accept bald, so replace the bintools' `ld`
      # (and add `ld.bald`) with bald's wrapped binaries.
      cc = prev.cc.override {
        bintools = prev.cc.bintools.override {
          extraBuildCommands = ''
            ln -fs ${bald}/bin/* "$out/bin"
          '';
        };
      };
    });
  in
  if stdenv.cc.isClang then
    # Also override a package's own -fuse-ld choice.
    stdenvAdapters.overrideMkDerivationArgs (args: {
      env = (args.env or { }) // {
        NIX_CFLAGS_LINK = toString (args.env.NIX_CFLAGS_LINK or "") + " -fuse-ld=bald";
      };
    }) stdenv'
  else
    stdenv'
