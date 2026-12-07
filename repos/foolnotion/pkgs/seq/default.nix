{ lib, stdenv, fetchFromGitHub, cmake, headerOnly ? false, enableAvx2 ? true 
, nix-update-script
}:

stdenv.mkDerivation rec {
  pname = "seq";
  version = "2.3";

  src = fetchFromGitHub {
    owner = "Thermadiag";
    repo = "seq";
    rev = "v${version}";
    sha256 = "sha256-K7JSq6PgKoMwl8RtqGipKkh71Ubvh2lf6bYIdGP2tq8=";
  };

  nativeBuildInputs = [ cmake ];

  cmakeFlags = [
    "-DHEADER_ONLY=${if headerOnly then "ON" else "OFF"}"
    "-DENABLE_AVX2=${if enableAvx2 then "ON" else "OFF"}"
    "-DCMAKE_CXX_FLAGS=-march=x86-64-v3"
  ];

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Collection of original C++11 STL-like containers and related tools";
    homepage = "https://github.com/Thermadiag/seq";
    license = licenses.mit;
    platforms = platforms.all;
    #maintainers = with maintainers; [ foolnotion ];
  };
}
