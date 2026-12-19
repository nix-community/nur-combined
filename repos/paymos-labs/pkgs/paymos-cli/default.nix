{ lib, buildGoModule, fetchFromGitHub }:

buildGoModule rec {
  pname = "paymos-cli";
  version = "1.0.0";

  src = fetchFromGitHub {
    owner = "Paymos-labs";
    repo = "paymos-cli";
    rev = "v${version}";
    sha256 = "1j41qv6w8fd2mpz5700rvgp7p5mbbxc7rp0yw0yp0w6fqjidb76p";
  };

  vendorHash = null;

  ldflags = [
    "-s"
    "-w"
  ];

  meta = with lib; {
    description = "Official zero-dependency Go CLI for the Paymos Merchant API v1 and HMAC-SHA256 webhook verification";
    homepage = "https://paymos.io/docs/testing";
    changelog = "https://github.com/Paymos-labs/paymos-cli/releases/tag/v${version}";
    license = licenses.mit;
    mainProgram = "paymos";
    platforms = platforms.unix;
  };
}
