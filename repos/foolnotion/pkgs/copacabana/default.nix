{ lib, stdenv, fetchFromGitHub 
, nix-update-script
}:
stdenv.mkDerivation rec {
  name = "copacabana";
  version = "9.0.0";

  src = fetchFromGitHub {
    owner = "jfalcou";
    repo = "copacabana";
    rev = "v${version}";
    hash = "sha256-XHHFPFEahNdz1/qBJbFtRQbWK39pV6IDu2BDYBWzdXM=";
  };

  installPhase = ''
    mkdir -p $out/copacabana/cmake/asset
    install -D $src/copacabana/cmake/*.cmake $out/copacabana/cmake/
    install -D $src/copacabana/cmake/asset/* $out/copacabana/cmake/asset/
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "CMake tools for the Kumi and Eve projects";
    homepage = "https://github.com/jfalcou/copacabana";
    license = licenses.boost;
    platforms = platforms.all;
  };
}
