{
  lib,
  stdenv,
  fetchFromGitHub,
  ncurses,
  pkg-config,
}:
stdenv.mkDerivation rec {
  pname = "snix";
  version = "c7e951d";
  src = fetchFromGitHub {
    owner = "ibuysausage";
    repo = "snix";
    rev = version;
    sha256 = "sha256-FY0vmbTd/dMEfX6JKwz+/WPDMH1YLTpeIaXpesl6LhU=";
  };
  nativeBuildInputs = [pkg-config ncurses];
  buildInputs = [ncurses];
  buildPhase = ''
    make 
  '';
  installPhase = ''
    install -Dm755 snix $out/bin/snix
  '';
  meta = with lib; {
    description = "Nix system manager tool";
    homepage = "https://github.com/ibuysausage/snix";
    platforms = platforms.linux;
    mainProgram = "snix";
  };
}
