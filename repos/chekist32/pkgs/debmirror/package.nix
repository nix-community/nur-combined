{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  perl,
  perlPackages,
  rsync,
  gnupg,
  xz,
  gzip,
  gnupatch,
  ed,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "debmirror";
  version = "2.47+deb13u1";

  src = fetchurl {
    url = "mirror://debian/pool/main/d/debmirror/debmirror_${finalAttrs.version}.tar.xz";
    hash = "sha256-ro3X9ZC+ASXYt+nMhx/+kTkbwdOt8q/qQ9kPiKUphRg=";
  };

  nativeBuildInputs = [
    makeWrapper
    perl
  ];
  buildInputs = [ perl ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 debmirror $out/bin/debmirror

    mkdir -p $out/share/man/man1
    pod2man debmirror $out/share/man/man1/debmirror.1

    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/debmirror \
      --prefix PERL5LIB : ${
        perlPackages.makeFullPerlPath [
          perlPackages.LWP
          perlPackages.LWPProtocolHttps
          perlPackages.LockFileSimple
        ]
      } \
      --prefix PATH : ${
        lib.makeBinPath [
          rsync
          gnupg
          xz
          gzip
          gnupatch
          ed
        ]
      }
  '';

  meta = {
    description = "Debian partial mirror script, with ftp, http, https and rsync support";
    homepage = "https://salsa.debian.org/debian/debmirror";
    license = lib.licenses.gpl2Plus;
    mainProgram = "debmirror";
    platforms = lib.platforms.unix;
  };
})
