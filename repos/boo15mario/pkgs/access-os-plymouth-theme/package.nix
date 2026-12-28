{ stdenv, lib, fetchFromGitHub }:

stdenv.mkDerivation {
  pname = "access-os-plymouth-theme";
  version = "1.0";

  src = fetchFromGitHub {
    owner = "boo15mario";
    repo = "access-os-plymouth-theme";
    rev = "a4fe1b2e7c1439f24958ea18bd8d30a927a0ea75";
    hash = "sha256-zE3RmJ3UzYiaZYlEUPDiOJkq3C5jleuvGA0pnq0BvhA=";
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
