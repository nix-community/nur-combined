{
  lib,
  stdenv,
  fetchFromGitHub,
  system-sendmail,
  ...
}:
stdenv.mkDerivation rec {
  pname = "nje-2";
  version = "unstable-2401012317";

  src = fetchFromGitHub {
    owner = "vifino";
    repo = "NJE-II";
    rev = "7cfc0dbefeb0bbcd86ebdd428e4ad14c5bd42d10";
    hash = "sha256-mH3M0tgfsrNql623ieCBtER1jfoqw+lEm2YBoYZ7Urc=";
  };

  postPatch = ''
    substituteInPlace Makefile \
      --replace-fail "/usr/local/nje/etc/nje.cf" "/etc/nje.cf" \
      --replace-fail "/usr/local/nje/etc/nje.pid" "/run/nje2/nje.pid" \
      --replace-fail "/usr/local/nje/var/spool/bitnet/" "/var/spool/bitnet/"

    substituteInPlace mailify.c mailify.sh \
      --replace-fail "/usr/lib/sendmail" "${system-sendmail}/bin/sendmail"

    substituteInPlace mailify.sh bmail.sh \
      --replace-fail "/usr/tmp" "/var/tmp"
  '';

  makeFlags = ["PREFIX=$(out)"];
  installTargets = "install_nouid";

  env.NIX_CFLAGS_COMPILE = "-std=gnu89";

  meta = with lib; {
    description = "'RSCS emulator' for UNIX";
    homepage = "https://github.com/vifino/NJE-2";
    license = licenses.publicDomain; # Is this right?
    platforms = platforms.unix;
    maintainers = with maintainers; [vifino];
  };
}
