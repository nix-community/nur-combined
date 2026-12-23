{
  lib,
  stdenv,
  fetchFromGitHub,
  system-sendmail,
  bashNonInteractive,
  # Main config file location.
  configFile ? "/etc/nje-ii/main.cf",
  pidFile ? "/run/nje-ii/nje.pid",
  spoolDir ? "/var/spool/bitnet",
  ...
}:
stdenv.mkDerivation rec {
  pname = "nje-ii";
  version = "unstable-2401012317";

  outputs = [
    "out"
    "man"
  ];

  src = fetchFromGitHub {
    owner = "HackerSmacker";
    repo = "NJE-II";
    rev = "4fa5d9e4eb5b7135424c1278da9a41e0ec6edf20";
    hash = "sha256-Dkcj/ZOm5xjhpFPyUjr96i55BdrxgSsrOZA2AX1Jj4Y=";
  };

  strictDeps = true;
  __structuredAttrs = true;

  buildInputs = [bashNonInteractive];

  postPatch = ''
    substituteInPlace Makefile \
      --replace-fail "/usr/local/nje/etc/nje.cf" "${configFile}" \
      --replace-fail "/usr/local/nje/etc/nje.pid" "${pidFile}" \
      --replace-fail "/usr/local/nje/var/spool/bitnet/" "${spoolDir}/" \
      --replace-fail "cp \''${MANSRCS} \''${MANDIR}" ""
    sed -Ei -e "s/^([[:space:]]+\-?ln )/\1 -s /" Makefile

    substituteInPlace mailify.c mailify.sh \
      --replace-fail "/usr/lib/sendmail" "${system-sendmail}/bin/sendmail"

    substituteInPlace mailify.sh bmail.sh \
      --replace-fail "/usr/tmp" "/var/tmp"
  '';

  makeFlags = ["PREFIX=$(out)" "MANDIR=$(man)"];
  installTargets = ["install_nouid" "install-man"];

  env.NIX_CFLAGS_COMPILE = "-Os -std=gnu89";

  meta = with lib; {
    description = "NJE 'RSCS emulator' for UNIX";
    homepage = "https://github.com/HackerSmacker/NJE-II";
    # FUNET distributes it freely on their FTP. Original Huji author stated it is OK.
    license = licenses.free;
    platforms = platforms.unix;
    maintainers = with maintainers; [vifino];
  };
}
