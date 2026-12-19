{ lib, stdenv, fetchFromGitHub, cmake }:

stdenv.mkDerivation rec {
  pname = "paymos-cpp-sdk";
  version = "1.0.3";

  src = fetchFromGitHub {
    owner = "Paymos-labs";
    repo = "cpp-sdk";
    rev = "v${version}";
    sha256 = "1c1vc5517rwd7rpps9r8ahkff9q9cszz914mkfvk4xwjfpm71pwp";
  };

  nativeBuildInputs = [ cmake ];

  doCheck = true;

  meta = with lib; {
    description = "Official zero-dependency C++17 SDK for Paymos Merchant API v1 request signing, webhook verification, and validators";
    homepage = "https://paymos.io/docs/server-sdks";
    changelog = "https://github.com/Paymos-labs/cpp-sdk/releases/tag/v${version}";
    license = licenses.mit;
    platforms = platforms.all;
  };
}
