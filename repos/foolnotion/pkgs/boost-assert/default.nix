{ lib, stdenv, fetchFromGitHub, boostConfig, boostCore 
, nix-update-script
}:

stdenv.mkDerivation rec {
  pname = "boost-assert";
  version = "1.93.0.beta1";

  src = fetchFromGitHub {
    owner = "boostorg";
    repo = "assert";
    rev = "boost-${version}";
    sha256 = "sha256-k2Fv7+3Fpr1axcJM54zj9ZXi62V0NblbU1x76Uj0P7A=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/include/boost
    cp -r include/boost/* $out/include/boost/
    runHook postInstall
  '';

  propagatedBuildInputs = [ boostConfig boostCore ];

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Boost assertion support headers";
    homepage = "https://github.com/boostorg/assert";
    license = licenses.boost;
    platforms = platforms.all;
  };
}