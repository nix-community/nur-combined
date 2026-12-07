{ lib, stdenv, fetchFromGitHub, cmake, gmp 
, nix-update-script
}:

stdenv.mkDerivation rec {
  pname = "mppp";
  version = "3.0.0";

  src = fetchFromGitHub {
    owner = "bluescarni";
    repo = "mppp";
    rev = "v${version}";
    hash = "sha256-1b+zlZycRZlx/XYqT2c6F2EX85VgrrI5G8OTIrxvN/c=";
  };

  nativeBuildInputs = [ cmake ];
  buildInputs = [ gmp ];

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "C++11/14/17/20 library for multiprecision arithmetic";
    homepage = "https://github.com/bluescarni/mppp";
    license = licenses.mpl20;
    platforms = platforms.all;
    #maintainers = with maintainers; [ foolnotion ];
  };
}
