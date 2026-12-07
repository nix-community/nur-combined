{ lib, stdenv, fetchFromGitHub, cmake, cpm-cmake, copacabana 
, nix-update-script
}:

stdenv.mkDerivation rec {
  pname = "kumi";
  version = "5.0.0";

  src = fetchFromGitHub {
    owner = "jfalcou";
    repo = "kumi";
    rev = "v${version}";
    hash = "sha256-t6gjOHdA5wskyzgNkGoDl7CSqvlFwmj4l0Zm3EKv2m4=";
  };

  nativeBuildInputs = [ cmake cpm-cmake ];

  preConfigure = ''
    mkdir cmake/cpm
    cp ${cpm-cmake}/share/cpm/CPM.cmake cmake/cpm/CPM_0.40.8.cmake
  '';

  cmakeFlags = [
    "-DCPM_SOURCE_CACHE=./cmake"
    "-DKUMI_BUILD_TEST=0"
    "-DCPM_COPACABANA_SOURCE=${copacabana}"
  ];

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "C++20 implementation of a tuple-like class";
    homepage = "https://github.com/jfalcou/kumi";
    license = licenses.boost;
    platforms = platforms.all;
    #maintainers = with maintainers; [ foolnotion ];
  };
}
