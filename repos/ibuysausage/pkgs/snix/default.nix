{
  lib,
  stdenv,
  fetchFromGitHub,
  ncurses,
  pkg-config,
}:
stdenv.mkDerivation rec {
  pname = "snix";
  version = "0982921";

  src = fetchFromGitHub {
    owner = "ibuysausage";
    repo = "snix";
    rev = version;
    sha256 = "sha256-HIm5yGZoRM6tEIM1md9/VZYJvMlMThIqWftSAirD0g8=";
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
