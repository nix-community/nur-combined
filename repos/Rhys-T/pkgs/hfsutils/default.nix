{ stdenv, lib, writeShellScript, fetchurl, fetchpatch, enableTclTk ? false, tcl, tk, maintainers }:

stdenv.mkDerivation rec {
  pname = "hfsutils";
  baseversion = "3.2.6";
  version = "${baseversion}-16";
  
  buildInputs = lib.optionals enableTclTk [tcl tk];
  configureFlags = [(lib.withFeatureAs enableTclTk "tcl" "${tcl}") (lib.withFeatureAs enableTclTk "tk" "${tk}")];
  env.NIX_CFLAGS_COMPILE = lib.optionalString enableTclTk "-Wno-error=incompatible-${lib.optionalString stdenv.cc.isClang "function-"}pointer-types";

  srcs = [
    # Actual source
    (fetchurl {
      name = "hfsutils-${baseversion}.tar.gz";
      urls = [
        "ftp://ftp.mars.org/pub/hfs/hfsutils-${baseversion}.tar.gz"
        "http://deb.debian.org/debian/pool/main/h/hfsutils/hfsutils_${baseversion}.orig.tar.gz"
      ];
      hash = "sha256-vJ0i1tJSuSDsnN8Y4At2VaYYmz809C5Y1bsVKVcomEA=";
    })

    # Debian packaging files, for the patches
    (fetchurl {
      name = "patches-${baseversion}.tar.xz";
      url = "http://deb.debian.org/debian/pool/main/h/hfsutils/hfsutils_${version}.debian.tar.xz";
      hash = "sha256-+hKLRwGwLVaY/Eu7OTrRqKVP3Zoz/60/3B8Q/QrRGok=";
    })
  ];

  sourceRoot = "hfsutils-${baseversion}";

  # Apply patches from debian
  prePatch = ''
    for p in $(cat ../debian/patches/series); do
      appendToVar patches "../debian/patches/$p"
    done
  '';

  patches = [
    ./patches/0001-Don-t-set-ug-id-unless-it-s-actually-different.patch
  ] ++ lib.optionals enableTclTk [
    ./patches/0002-Rename-bitmaps-to-avoid-conflict-with-Mac-builtins.patch
    (fetchpatch {
      name = "0003-xhfs-Use-Tcl_Alloc-Tcl_Free-as-required-when-interac.patch";
      url = "https://github.com/JotaRandom/hfsutils/commit/e62ea3c5ac49ca894db853d966f1cd2cb808f35c.patch";
      hash = "sha256-gEvzZAHb3cfGY8/gQI9woK48a+cn+wiXhhslHgg/osI=";
    })
  ];

  postPatch = ''
    touch .stamp/*

    for configure in configure */configure; do
      sed -i 's/^main()/int main()/' "$configure"
    done
    substituteInPlace Makefile.in \
      --replace-fail '"$(BINDEST)/."' \
                '-Dt "$(BINDEST)"' \
      --replace-fail '"$(MANDEST)' \
                '-DT "$(MANDEST)'
    
    sed -i '1i\
    #include <string.h>
    ' hpwd.c
  '' + lib.optionalString enableTclTk ''
    substituteInPlace tclhfs.c \
      --replace-fail 'Tcl_Free(listv);' 'Tcl_Free((char*)listv);' \
      --replace-fail 'Tcl_Free(fargv);' 'Tcl_Free((char*)fargv);'
  '';

  meta = {
    description = "Tools for reading and writing Macintosh HFS volumes";
    longDescription = ''
      HFS is the "Hierarchical File System," the native volume format used on modern Macintosh computers. `hfsutils` is the name of a comprehensive software package being developed to permit manipulation of HFS volumes from UNIX and other systems.
    '';
    # maintainers = with maintainers; [ dtzWill ];
    maintainers = [maintainers.Rhys-T];
    license = lib.licenses.gpl2Plus;
    homepage = "https://www.mars.org/home/rob/proj/hfs";
  };
  
  passthru._Rhys-T.flakeApps = name: hfsutils: lib.optionalAttrs enableTclTk {
    xhfs = {
      type = "app";
      program = lib.getExe' hfsutils "xhfs";
    };
  };
}
