{
  lib,
  stdenv,
  fetchFromGitHub,
  ncurses,
  pkg-config,
}:
stdenv.mkDerivation rec {
  pname = "snix";
  version = "9b88d66";
  src = fetchFromGitHub {
    owner = "ibuysausage";
    repo = "snix";
    rev = version;
    sha256 = "sha256-vvWUYz+StvZXDdXqdEnq5Qw7BdSDutlodhvy2tdy4n4=";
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
