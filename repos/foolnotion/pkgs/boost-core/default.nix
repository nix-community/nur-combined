{ lib, stdenv, fetchFromGitHub, boostConfig 
, nix-update-script
}:

stdenv.mkDerivation rec {
  pname = "boost-core";
  version = "1.93.0.beta1";

  src = fetchFromGitHub {
    owner = "boostorg";
    repo = "core";
    rev = "boost-${version}";
    sha256 = "sha256-TyQJ5d6viCjMgoPsiMu/TwJeeCb8m7xlH8Y5kkynoFY=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/include/boost
    cp -r include/boost/* $out/include/boost/
    runHook postInstall
  '';

  propagatedBuildInputs = [ boostConfig ];

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Boost core utility headers";
    homepage = "https://github.com/boostorg/core";
    license = licenses.boost;
    platforms = platforms.all;
  };
}