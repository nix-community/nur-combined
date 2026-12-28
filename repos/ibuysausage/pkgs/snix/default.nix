{
  lib,
  stdenv,
  fetchFromGitHub,
  ncurses,
  pkg-config,
}:
stdenv.mkDerivation rec {
  pname = "snix";
  version = "e5732f5";

  src = fetchFromGitHub {
    owner = "ibuysausage";
    repo = "snix";
    rev = version;
    sha256 = "sha256-JaGN1xm/vLAKcj4YDpu64V4d9imKBHJxex2hqhNDVGU=";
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
