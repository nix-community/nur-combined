{ stdenv, lib, fetchFromGitHub }:

stdenv.mkDerivation {
  pname = "access-os-plymouth-theme";
  version = "1.0";

  src = fetchFromGitHub {
    owner = "boo15mario";
    repo = "access-os-plymouth-theme";
    rev = "72adad3cd8cc76f19d270dad222038f2cb4fe6ce";
    hash = "sha256-f3NfQXP4xR0/Nz2SS8nK+ZxXhGrkCtVhIYTPCE5ijWg=";
  };

  installPhase = ''
    mkdir -p $out/share/plymouth/themes
    cp -r access-os-boot $out/share/plymouth/themes/
  '';

  meta = with lib; {
    description = "Official Plymouth boot splash theme for access-OS.";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
