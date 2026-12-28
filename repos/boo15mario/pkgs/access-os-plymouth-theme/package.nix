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
    # The shipped .plymouth hardcodes the Fedora FHS ImageDir
    # (/usr/share/plymouth/themes/access-os-boot/assets), which
    # does not exist on NixOS: the two-step plugin would find no
    # assets and the splash would render nothing. Point ImageDir
    # at this package's store path instead - in the running
    # system it resolves directly, and NixOS's initrd theme fixup
    # rewrites store-path theme references into the initrd's
    # /etc/plymouth/themes layout.
    substituteInPlace $out/share/plymouth/themes/access-os-boot/access-os-boot.plymouth \
      --replace-fail "/usr/share/plymouth/themes/access-os-boot" \
        "$out/share/plymouth/themes/access-os-boot"
  '';

  meta = with lib; {
    description = "Official Plymouth boot splash theme for access-OS.";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
