# `sponge` utility, from `moreutils` package, but built in such a way as to have no perl runtime dependencies
{
  moreutils,
}:
moreutils.overrideAttrs (prevAttrs: {
  pname = "sponge";
  makeFlags = (prevAttrs.makeFlags or [ ]) ++ [
    "BINS=sponge"
    "MANS=sponge.1"
    "PERLSCRIPTS=sponge" # Makefile errors if empty, but this works :)
  ];
  buildInputs = [ ]; # sponge has no runtime perl deps => disable

  meta = (prevAttrs.meta or { }) // {
    mainProgram = "sponge";
  };
})
# linkBinIntoOwnPackage moreutils "sponge"
