{ lib, stdenv, fetchFromGitHub, cmake, fmt
, nix-update-script
}:

stdenv.mkDerivation rec {
  pname = "cpp-lazy";
  version = "9.0.1";

  src = fetchFromGitHub {
    owner = "MarcDirven";
    repo = "cpp-lazy";
    rev = "v${version}";
    hash = "sha256-MqYVlK1cHyBSNlusHvChm6eTaAEZzqpwwrzB9JUVD+g=";
  };

  nativeBuildInputs = [ cmake ];
  propagatedBuildInputs = [ fmt ];

  postPatch = ''
    substituteInPlace cmake/cpp-lazyConfig.cmake.in \
      --replace-fail 'if (CPP_LAZY_USE_INSTALLED_FMT)' 'if (@CPP_LAZY_USE_INSTALLED_FMT@)'
  '';

  cmakeFlags = [
    "-DCPP_LAZY_INSTALL=ON"
    "-DCPP_LAZY_USE_INSTALLED_FMT=ON"
  ];

  postInstall = ''
    rm "$out/lib/pkgconfig/cpp-lazy.pc"
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "A fast C++11/14/17/20 header only library for lazy evaluation and function tools";
    homepage = "https://github.com/MarcDirven/cpp-lazy";
    license = licenses.mit;
    platforms = platforms.all;
    #maintainers = with maintainers; [ foolnotion ];
  };
}
