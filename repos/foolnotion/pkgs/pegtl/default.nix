{ lib, stdenv, fetchFromGitHub, cmake 
, nix-update-script
}:

stdenv.mkDerivation rec {
  pname = "PEGTL";
  version = "4.0.2";

  src = fetchFromGitHub {
    owner = "taocpp";
    repo = "PEGTL";
    rev = "${version}";
    sha256 = "sha256-eOwUwnyvQwMNHzISOwhxfh83ij36iGvoUK4g7ZmaRDI=";
  };

  nativeBuildInputs = [ cmake ];

  cmakeFlags = [
    "-DPEGTL_BUILD_TESTS=OFF"
    "-DPEGTL_BUILD_EXAMPLES=OFF"
    "-DPEGTL_INSTALL_DOC_DIR=share/pegtl"
    "-DPEGTL_INSTALL_CMAKE_DIR=share/pegtl/cmake"
  ];

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Zero-dependency C++ header-only parser combinator library.";
    homepage = "https://github.com/taocpp/PEGTL";
    license = licenses.boost;
    platforms = platforms.all;
    #maintainers = with maintainers; [ foolnotion ];
  };
}
