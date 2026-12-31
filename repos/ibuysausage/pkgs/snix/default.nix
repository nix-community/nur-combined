{
  lib,
  stdenv,
  fetchFromGitHub,
  ncurses,
  pkg-config,
}:
stdenv.mkDerivation rec {
  pname = "snix";
  version = "6e26a23";
  src = fetchFromGitHub {
    owner = "ibuysausage";
    repo = "snix";
    rev = version;
    sha256 = "sha256-6wgNAqLNQJ840zsTWb60j9yebaV1IVfzkd9T1DxLd+I=";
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
