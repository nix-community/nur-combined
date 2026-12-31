{
  lib,
  stdenv,
  fetchFromGitHub,
}:

stdenv.mkDerivation {
  pname = "pciids";
  version = "0-unstable-2026-12-27";

  src = fetchFromGitHub {
    owner = "pciutils";
    repo = "pciids";
    rev = "2005988e3594662d73650891bc671209b7798558";
    hash = "sha256-nWS74EABouhOy0kSZEhoQcCOwBGObnDoBGgxptomDOc=";
  };

  installPhase = ''
    install -Dm644 "$src/pci.ids" "$out/pci.ids"
  '';

  meta = {
    description = "The pci.ids file";
    homepage = "https://github.com/pciutils/pciids";
    license = with lib.licenses; [ gpl2Plus bsd3 ];
    maintainers =
      let m = lib.maintainers or {};
      in lib.optionals (m ? szanko) [ m.szanko ];
    platforms = lib.platforms.all;
  };
}
