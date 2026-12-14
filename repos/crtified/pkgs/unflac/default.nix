{ lib, buildGoModule, fetchgit }:

buildGoModule rec {
  pname = "unflac";
  version = "1.4";

  src = fetchgit {
    url = "https://git.sr.ht/~ft/unflac";
    # Tags on sr.ht are refs/tags/<version>; note that this repo also uses the
    # `0.9`/`1.0`/... tag names without a `v` prefix.
    rev = "refs/tags/${version}";
    hash = "sha256-1Mpo1eBjfAudl7Lc6DUstEnWlY6G4ZFT9jm9JoWxPlk=";
  };

  vendorHash = "sha256-T/oI2V+c+TKbFtxSI3k5WsaOfkpFm1TKz1mGX4ZO2/E=";
  proxyVendor = true;

  doCheck = false;

  meta = with lib; {
    homepage = "https://sr.ht/~ft/unflac/";
    description =
      "A command line tool for fast frame accurate audio image + cue sheet splitting.";
    license = licenses.mit;
  };
}
