{ stdenv, lib, fetchFromGitHub }:

stdenv.mkDerivation {
  pname = "access-grub";
  version = "1.0";

  src = fetchFromGitHub {
    owner = "Boo15mario";
    repo = "access-grub";
    rev = "fb0719ddf27c2f374a5f6c04f359e6c8a7dfe4c3";
    hash = "sha256-06ozTwf+aOUgHghbbA/sIqMPzPMrYx+jENpMtffc3vg=";
  };

  installPhase = ''
    mkdir -p $out
    cp -r ./red-white-grub/* $out/
  '' ;

  meta = with lib; {
    description = "A red and white high-contrast GRUB theme for accessibility.";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
