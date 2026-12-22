# PCRE1 reached end of life and was removed from nixpkgs after 26.05. It is kept
# here only for dikte-bin, whose bundled glib links libpcre.so.3; do not use it
# for anything else.
{
  lib,
  stdenv,
  fetchurl,
}:
stdenv.mkDerivation rec {
  pname = "pcre";
  version = "8.45";

  src = fetchurl {
    url = "mirror://sourceforge/project/pcre/pcre/${version}/pcre-${version}.tar.bz2";
    hash = "sha256-Ta5v3NK7C7bDe1+Xwzwr6VTadDmFNpzdrDVG4yGL/7g=";
  };

  # The JIT uses instructions that CET shadow stacks reject.
  hardeningDisable = ["shadowstack"];

  configureFlags = [
    "--enable-unicode-properties"
    "--disable-cpp"
    "--enable-jit=auto"
  ];

  meta = {
    homepage = "https://www.pcre.org/";
    description = "Library for Perl Compatible Regular Expressions (end of life, for dikte-bin only)";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.linux;
  };
}
