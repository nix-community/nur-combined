{ stdenv, lib, fetchFromGitHub }:

stdenv.mkDerivation {
  pname = "access-grub";
  version = "1.1";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "access-grub";
    rev = "205824d08036a1f9c482c2c2618600893b706af6";
    hash = "sha256-SoFg9fclX5pTA2hY/s/TS116J0qa4oJIcATgJ1sWIBg=";
  };

  installPhase = ''
    mkdir -p $out
    cp -r ./access-os-grub/* $out/
  '';

  meta = with lib; {
    description = "Dark ocean access-OS GRUB theme with bundled fonts and branding.";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
